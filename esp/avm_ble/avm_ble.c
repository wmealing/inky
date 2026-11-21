/*
 * avm_ble: Bluetooth LE for AtomVM on the ESP32, over ESP-IDF's NimBLE host.
 *
 * AtomVM has no Bluetooth of its own; this component adds the little the
 * inky ESP needs, as NIFs in a module `ble' (no .beam: AtomVM resolves
 * platform NIFs before looking for a module):
 *
 *   ble:start() -> ok | {error, Reason}
 *       Start the controller and NimBLE's host task, waiting up to 3s for
 *       the host to sync with the controller. Again once started: ok.
 *
 *   ble:scan(DurationMs, Pid) -> ok | {error, busy | not_ready | Code}
 *       One active scan. Every advert is folded into a table here (one row
 *       per address, the strongest RSSI, the last name and company id heard),
 *       so the VM sees one message per scan, not one per advert: Pid gets
 *       {ble_scan_done, Reason} when it ends (Reason 0 is a normal end).
 *   ble:scan_stop() -> ok
 *       End a scan early. NimBLE sends no completion for a cancelled scan,
 *       so neither does this.
 *   ble:scan_results() -> [{Mac, public | random, Rssi, Name | undefined,
 *                           Company | undefined}]
 *       The table from the last scan. Mac is <<"aa:bb:cc:dd:ee:ff">>.
 *
 *   ble:gatt(Pid, Mac, Random, Op) -> ok | {error, busy | not_ready | badarg | Code}
 *       Connect to Mac (Random: whether its address is random), do Op, and
 *       disconnect. Op is `list' (discover every characteristic) or
 *       {read, Uuid} (read the first characteristic with that UUID; Uuid is
 *       2 or 16 bytes, big-endian as written). Pid gets {ble_gatt_done,
 *       Status} once disconnected (0: success). Never while scanning: stop
 *       the scan first.
 *   ble:gatt_cancel() -> ok
 *       Give up on the connection in progress; {ble_gatt_done, _} follows.
 *   ble:gatt_result() -> {ok, Value} | {ok, [{Uuid, Properties, Handle}]}
 *                        | {error, busy | Status}
 *       The outcome of the last gatt/4: the value read, or the
 *       characteristics (Uuid as NimBLE prints it, Properties its bit mask).
 *
 * NimBLE's callbacks run on its host task, not the VM's, so everything they
 * touch is behind `lock', and they reach Erlang only through
 * globalcontext_send_message_from_task with a small term built on the stack.
 * The results are built by the NIFs, on the caller's own heap.
 */

#include <sdkconfig.h>

#include <stdio.h>
#include <string.h>

#include <freertos/FreeRTOS.h>
#include <freertos/semphr.h>
#include <freertos/task.h>
#include <nvs_flash.h>

#include "host/ble_hs.h"
#include "host/util/util.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"

#include <atom.h>
#include <context.h>
#include <defaultatoms.h>
#include <globalcontext.h>
#include <memory.h>
#include <nifs.h>
#include <portnifloader.h>
#include <term.h>

#define MAX_SEEN 96
#define MAX_NAME 29
#define MAX_VALUE 512
#define MAX_CHRS 40
#define MAC_LEN 17
#define CONNECT_TIMEOUT_MS 10000
#define SYNC_WAIT_MS 3000
// gatt status before the procedure has finished
#define PENDING (-1)

enum State
{
    OFF,
    IDLE,
    SCANNING,
    CONNECTING,
    CONNECTED
};

enum Op
{
    OP_LIST,
    OP_READ
};

struct Seen
{
    ble_addr_t addr;
    int8_t rssi;
    uint8_t name_len;
    char name[MAX_NAME];
    int32_t company; // -1: none heard
};

struct Chr
{
    char uuid[BLE_UUID_STR_LEN];
    uint8_t props;
    uint16_t handle;
};

static struct
{
    SemaphoreHandle_t lock;
    GlobalContext *global;
    volatile bool synced;
    uint8_t own_addr_type;
    enum State state;

    int32_t scan_owner;
    struct Seen seen[MAX_SEEN];
    int n_seen;

    int32_t gatt_owner;
    enum Op op;
    ble_uuid_any_t uuid;
    uint16_t conn;
    int status;
    uint8_t value[MAX_VALUE];
    uint16_t value_len;
    bool have_value;
    struct Chr chrs[MAX_CHRS];
    int n_chrs;
} ble = { .state = OFF, .conn = BLE_HS_CONN_HANDLE_NONE };

static term scan_done_atom;
static term gatt_done_atom;

static int gap_event(struct ble_gap_event *event, void *arg);

// --- messages to the VM (from NimBLE's task) -------------------------------

static void send_done(int32_t owner, term tag, int status)
{
    BEGIN_WITH_STACK_HEAP(TUPLE_SIZE(2), heap);
    {
        term msg = term_alloc_tuple(2, &heap);
        term_put_tuple_element(msg, 0, tag);
        term_put_tuple_element(msg, 1, term_from_int(status));
        globalcontext_send_message_from_task(ble.global, owner, NormalMessage, msg);
    }
    END_WITH_STACK_HEAP(heap, ble.global);
}

// --- the host task ----------------------------------------------------------

static void on_sync(void)
{
    ble_hs_util_ensure_addr(0);
    if (ble_hs_id_infer_auto(0, &ble.own_addr_type) == 0) {
        ble.synced = true;
    }
}

static void on_reset(int reason)
{
    UNUSED(reason);
    ble.synced = false;
}

static void host_task(void *param)
{
    UNUSED(param);
    nimble_port_run();
    nimble_port_freertos_deinit();
}

// --- scanning ---------------------------------------------------------------

static void record(const struct ble_gap_disc_desc *disc)
{
    struct ble_hs_adv_fields fields;
    bool parsed = ble_hs_adv_parse_fields(&fields, disc->data, disc->length_data) == 0;

    xSemaphoreTake(ble.lock, portMAX_DELAY);
    struct Seen *s = NULL;
    for (int i = 0; i < ble.n_seen; i++) {
        if (ble_addr_cmp(&ble.seen[i].addr, &disc->addr) == 0) {
            s = &ble.seen[i];
            break;
        }
    }
    if (s == NULL && ble.n_seen < MAX_SEEN) {
        s = &ble.seen[ble.n_seen++];
        memset(s, 0, sizeof(*s));
        s->addr = disc->addr;
        s->rssi = disc->rssi;
        s->company = -1;
    }
    if (s != NULL) {
        if (disc->rssi > s->rssi) {
            s->rssi = disc->rssi;
        }
        if (parsed && fields.name != NULL && fields.name_len > 0) {
            s->name_len = fields.name_len > MAX_NAME ? MAX_NAME : fields.name_len;
            memcpy(s->name, fields.name, s->name_len);
        }
        if (parsed && fields.mfg_data != NULL && fields.mfg_data_len >= 2) {
            s->company = fields.mfg_data[0] | (fields.mfg_data[1] << 8);
        }
    }
    xSemaphoreGive(ble.lock);
}

// --- GATT -------------------------------------------------------------------

static void end_connection(uint16_t conn, int status)
{
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    if (ble.status == PENDING) {
        ble.status = status;
    }
    xSemaphoreGive(ble.lock);
    ble_gap_terminate(conn, BLE_ERR_REM_USER_CONN_TERM);
}

static int read_cb(uint16_t conn, const struct ble_gatt_error *error, struct ble_gatt_attr *attr, void *arg)
{
    UNUSED(arg);
    if (error->status == 0 && attr != NULL) {
        xSemaphoreTake(ble.lock, portMAX_DELAY);
        if (!ble.have_value) {
            uint16_t len = OS_MBUF_PKTLEN(attr->om);
            if (len > MAX_VALUE) {
                len = MAX_VALUE;
            }
            os_mbuf_copydata(attr->om, 0, len, ble.value);
            ble.value_len = len;
            ble.have_value = true;
        }
        xSemaphoreGive(ble.lock);
        return 0;
    }
    // BLE_HS_EDONE after the last attribute, or the procedure failed.
    int status = ble.have_value ? 0 : (error->status == BLE_HS_EDONE ? BLE_HS_ENOENT : error->status);
    end_connection(conn, status);
    return 0;
}

static int chr_cb(uint16_t conn, const struct ble_gatt_error *error, const struct ble_gatt_chr *chr, void *arg)
{
    UNUSED(arg);
    if (error->status == 0 && chr != NULL) {
        xSemaphoreTake(ble.lock, portMAX_DELAY);
        if (ble.n_chrs < MAX_CHRS) {
            struct Chr *c = &ble.chrs[ble.n_chrs++];
            ble_uuid_to_str(&chr->uuid.u, c->uuid);
            c->props = chr->properties;
            c->handle = chr->val_handle;
        }
        xSemaphoreGive(ble.lock);
        return 0;
    }
    end_connection(conn, error->status == BLE_HS_EDONE ? 0 : error->status);
    return 0;
}

static void gatt_finished(int reason)
{
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    ble.state = IDLE;
    ble.conn = BLE_HS_CONN_HANDLE_NONE;
    if (ble.status == PENDING) {
        ble.status = reason == 0 ? BLE_HS_EUNKNOWN : reason;
    }
    int status = ble.status;
    int32_t owner = ble.gatt_owner;
    xSemaphoreGive(ble.lock);
    send_done(owner, gatt_done_atom, status);
}

static void connected(uint16_t conn)
{
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    ble.conn = conn;
    ble.state = CONNECTED;
    enum Op op = ble.op;
    xSemaphoreGive(ble.lock);

    int rc = op == OP_READ
        ? ble_gattc_read_by_uuid(conn, 1, 0xffff, &ble.uuid.u, read_cb, NULL)
        : ble_gattc_disc_all_chrs(conn, 1, 0xffff, chr_cb, NULL);
    if (rc != 0) {
        end_connection(conn, rc);
    }
}

static int gap_event(struct ble_gap_event *event, void *arg)
{
    UNUSED(arg);
    switch (event->type) {
        case BLE_GAP_EVENT_DISC:
            record(&event->disc);
            break;

        case BLE_GAP_EVENT_DISC_COMPLETE: {
            xSemaphoreTake(ble.lock, portMAX_DELAY);
            if (ble.state == SCANNING) {
                ble.state = IDLE;
            }
            int32_t owner = ble.scan_owner;
            xSemaphoreGive(ble.lock);
            send_done(owner, scan_done_atom, event->disc_complete.reason);
            break;
        }

        case BLE_GAP_EVENT_CONNECT:
            if (event->connect.status == 0) {
                connected(event->connect.conn_handle);
            } else {
                gatt_finished(event->connect.status);
            }
            break;

        case BLE_GAP_EVENT_DISCONNECT:
            gatt_finished(event->disconnect.reason);
            break;

        default:
            break;
    }
    return 0;
}

// --- NIFs -------------------------------------------------------------------

static term make_atom(Context *ctx, AtomString name)
{
    return globalcontext_make_atom(ctx->global, name);
}

static term error_tuple(Context *ctx, term reason)
{
    if (UNLIKELY(memory_ensure_free(ctx, TUPLE_SIZE(2)) != MEMORY_GC_OK)) {
        RAISE_ERROR(OUT_OF_MEMORY_ATOM);
    }
    term t = term_alloc_tuple(2, &ctx->heap);
    term_put_tuple_element(t, 0, ERROR_ATOM);
    term_put_tuple_element(t, 1, reason);
    return t;
}

static term busy_or_not_ready(Context *ctx)
{
    return ble.synced
        ? error_tuple(ctx, make_atom(ctx, ATOM_STR("\x4", "busy")))
        : error_tuple(ctx, make_atom(ctx, ATOM_STR("\x9", "not_ready")));
}

static term nif_start(Context *ctx, int argc, term argv[])
{
    UNUSED(argc);
    UNUSED(argv);
    if (ble.state != OFF) {
        return OK_ATOM;
    }
    scan_done_atom = make_atom(ctx, ATOM_STR("\xd", "ble_scan_done"));
    gatt_done_atom = make_atom(ctx, ATOM_STR("\xd", "ble_gatt_done"));
    ble.global = ctx->global;
    ble.lock = xSemaphoreCreateMutex();

    // AtomVM's network driver initialises NVS too; either may go first.
    esp_err_t err = nvs_flash_init();
    if (err != ESP_OK && err != ESP_ERR_NVS_NO_FREE_PAGES && err != ESP_ERR_NVS_NEW_VERSION_FOUND) {
        return error_tuple(ctx, term_from_int(err));
    }
    err = nimble_port_init();
    if (err != ESP_OK) {
        return error_tuple(ctx, term_from_int(err));
    }
    ble_hs_cfg.sync_cb = on_sync;
    ble_hs_cfg.reset_cb = on_reset;
    nimble_port_freertos_init(host_task);
    ble.state = IDLE;

    for (int waited = 0; !ble.synced && waited < SYNC_WAIT_MS; waited += 50) {
        vTaskDelay(pdMS_TO_TICKS(50));
    }
    return ble.synced ? OK_ATOM : error_tuple(ctx, make_atom(ctx, ATOM_STR("\x9", "not_ready")));
}

static term nif_scan(Context *ctx, int argc, term argv[])
{
    UNUSED(argc);
    VALIDATE_VALUE(argv[0], term_is_integer);
    VALIDATE_VALUE(argv[1], term_is_local_pid);
    avm_int_t ms = term_to_int(argv[0]);
    if (ms <= 0 || ms > 60000) {
        RAISE_ERROR(BADARG_ATOM);
    }

    xSemaphoreTake(ble.lock, portMAX_DELAY);
    if (!ble.synced || ble.state != IDLE) {
        xSemaphoreGive(ble.lock);
        return busy_or_not_ready(ctx);
    }
    ble.n_seen = 0;
    ble.scan_owner = term_to_local_process_id(argv[1]);
    ble.state = SCANNING;
    xSemaphoreGive(ble.lock);

    struct ble_gap_disc_params params = { 0 };
    params.passive = 0; // active: scan responses carry most names
    params.filter_duplicates = 0; // every advert, for the strongest RSSI
    int rc = ble_gap_disc(ble.own_addr_type, ms, &params, gap_event, NULL);
    if (rc != 0) {
        xSemaphoreTake(ble.lock, portMAX_DELAY);
        ble.state = IDLE;
        xSemaphoreGive(ble.lock);
        return error_tuple(ctx, term_from_int(rc));
    }
    return OK_ATOM;
}

static term nif_scan_stop(Context *ctx, int argc, term argv[])
{
    UNUSED(ctx);
    UNUSED(argc);
    UNUSED(argv);
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    if (ble.state == SCANNING) {
        ble_gap_disc_cancel();
        ble.state = IDLE;
    }
    xSemaphoreGive(ble.lock);
    return OK_ATOM;
}

static void format_mac(const ble_addr_t *addr, char out[MAC_LEN + 1])
{
    const uint8_t *v = addr->val; // little-endian
    snprintf(out, MAC_LEN + 1, "%02x:%02x:%02x:%02x:%02x:%02x", v[5], v[4], v[3], v[2], v[1], v[0]);
}

static bool parse_mac(term t, ble_addr_t *addr)
{
    if (!term_is_binary(t) || term_binary_size(t) != MAC_LEN) {
        return false;
    }
    char s[MAC_LEN + 1];
    memcpy(s, term_binary_data(t), MAC_LEN);
    s[MAC_LEN] = '\0';
    unsigned int b[6];
    char tail;
    if (sscanf(s, "%2x:%2x:%2x:%2x:%2x:%2x%c", &b[0], &b[1], &b[2], &b[3], &b[4], &b[5], &tail) != 6) {
        return false;
    }
    for (int i = 0; i < 6; i++) {
        addr->val[5 - i] = (uint8_t) b[i];
    }
    return true;
}

static term nif_scan_results(Context *ctx, int argc, term argv[])
{
    UNUSED(argc);
    UNUSED(argv);
    size_t per_row = CONS_SIZE + TUPLE_SIZE(5) + term_binary_heap_size(MAC_LEN) + term_binary_heap_size(MAX_NAME);
    if (UNLIKELY(memory_ensure_free(ctx, MAX_SEEN * per_row) != MEMORY_GC_OK)) {
        RAISE_ERROR(OUT_OF_MEMORY_ATOM);
    }
    term public_atom = make_atom(ctx, ATOM_STR("\x6", "public"));
    term random_atom = make_atom(ctx, ATOM_STR("\x6", "random"));

    term list = term_nil();
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    for (int i = 0; i < ble.n_seen; i++) {
        const struct Seen *s = &ble.seen[i];
        char mac[MAC_LEN + 1];
        format_mac(&s->addr, mac);
        bool random = s->addr.type == BLE_ADDR_RANDOM || s->addr.type == BLE_ADDR_RANDOM_ID;
        term row = term_alloc_tuple(5, &ctx->heap);
        term_put_tuple_element(row, 0, term_from_literal_binary(mac, MAC_LEN, &ctx->heap, ctx->global));
        term_put_tuple_element(row, 1, random ? random_atom : public_atom);
        term_put_tuple_element(row, 2, term_from_int(s->rssi));
        term_put_tuple_element(row, 3,
            s->name_len > 0 ? term_from_literal_binary(s->name, s->name_len, &ctx->heap, ctx->global) : UNDEFINED_ATOM);
        term_put_tuple_element(row, 4, s->company >= 0 ? term_from_int(s->company) : UNDEFINED_ATOM);
        list = term_list_prepend(row, list, &ctx->heap);
    }
    xSemaphoreGive(ble.lock);
    return list;
}

static bool parse_uuid(term t, ble_uuid_any_t *uuid)
{
    if (!term_is_binary(t)) {
        return false;
    }
    const uint8_t *b = (const uint8_t *) term_binary_data(t);
    switch (term_binary_size(t)) {
        case 2:
            uuid->u16.u.type = BLE_UUID_TYPE_16;
            uuid->u16.value = (b[0] << 8) | b[1];
            return true;
        case 16:
            uuid->u128.u.type = BLE_UUID_TYPE_128;
            for (int i = 0; i < 16; i++) {
                uuid->u128.value[i] = b[15 - i]; // NimBLE keeps it little-endian
            }
            return true;
        default:
            return false;
    }
}

static term nif_gatt(Context *ctx, int argc, term argv[])
{
    UNUSED(argc);
    VALIDATE_VALUE(argv[0], term_is_local_pid);
    ble_addr_t addr;
    if (!parse_mac(argv[1], &addr)) {
        RAISE_ERROR(BADARG_ATOM);
    }
    addr.type = argv[2] == TRUE_ATOM ? BLE_ADDR_RANDOM : BLE_ADDR_PUBLIC;
    term op = argv[3];
    enum Op kind;
    ble_uuid_any_t uuid = { 0 };
    if (op == make_atom(ctx, ATOM_STR("\x4", "list"))) {
        kind = OP_LIST;
    } else if (term_is_tuple(op) && term_get_tuple_arity(op) == 2
        && term_get_tuple_element(op, 0) == make_atom(ctx, ATOM_STR("\x4", "read"))
        && parse_uuid(term_get_tuple_element(op, 1), &uuid)) {
        kind = OP_READ;
    } else {
        RAISE_ERROR(BADARG_ATOM);
    }

    xSemaphoreTake(ble.lock, portMAX_DELAY);
    if (!ble.synced || ble.state != IDLE) {
        xSemaphoreGive(ble.lock);
        return busy_or_not_ready(ctx);
    }
    ble.gatt_owner = term_to_local_process_id(argv[0]);
    ble.op = kind;
    ble.uuid = uuid;
    ble.status = PENDING;
    ble.have_value = false;
    ble.value_len = 0;
    ble.n_chrs = 0;
    ble.state = CONNECTING;
    xSemaphoreGive(ble.lock);

    int rc = ble_gap_connect(ble.own_addr_type, &addr, CONNECT_TIMEOUT_MS, NULL, gap_event, NULL);
    if (rc != 0) {
        xSemaphoreTake(ble.lock, portMAX_DELAY);
        ble.state = IDLE;
        ble.status = rc;
        xSemaphoreGive(ble.lock);
        return error_tuple(ctx, term_from_int(rc));
    }
    return OK_ATOM;
}

static term nif_gatt_cancel(Context *ctx, int argc, term argv[])
{
    UNUSED(ctx);
    UNUSED(argc);
    UNUSED(argv);
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    enum State state = ble.state;
    uint16_t conn = ble.conn;
    xSemaphoreGive(ble.lock);
    if (state == CONNECTING) {
        // The connect event that follows carries BLE_HS_EAPP.
        ble_gap_conn_cancel();
    } else if (state == CONNECTED) {
        end_connection(conn, BLE_HS_ETIMEOUT);
    }
    return OK_ATOM;
}

static term nif_gatt_result(Context *ctx, int argc, term argv[])
{
    UNUSED(argc);
    UNUSED(argv);
    size_t need = TUPLE_SIZE(2) + term_binary_heap_size(MAX_VALUE)
        + MAX_CHRS * (CONS_SIZE + TUPLE_SIZE(3) + term_binary_heap_size(BLE_UUID_STR_LEN));
    if (UNLIKELY(memory_ensure_free(ctx, need) != MEMORY_GC_OK)) {
        RAISE_ERROR(OUT_OF_MEMORY_ATOM);
    }
    xSemaphoreTake(ble.lock, portMAX_DELAY);
    term result;
    if (ble.state != IDLE && ble.state != OFF) {
        xSemaphoreGive(ble.lock);
        return error_tuple(ctx, make_atom(ctx, ATOM_STR("\x4", "busy")));
    } else if (ble.status != 0) {
        result = term_from_int(ble.status);
    } else if (ble.op == OP_READ) {
        result = term_from_literal_binary(ble.value, ble.value_len, &ctx->heap, ctx->global);
    } else {
        result = term_nil();
        for (int i = ble.n_chrs - 1; i >= 0; i--) {
            const struct Chr *c = &ble.chrs[i];
            term row = term_alloc_tuple(3, &ctx->heap);
            term_put_tuple_element(row, 0, term_from_literal_binary(c->uuid, strlen(c->uuid), &ctx->heap, ctx->global));
            term_put_tuple_element(row, 1, term_from_int(c->props));
            term_put_tuple_element(row, 2, term_from_int(c->handle));
            result = term_list_prepend(row, result, &ctx->heap);
        }
    }
    bool ok = ble.status == 0;
    xSemaphoreGive(ble.lock);

    term t = term_alloc_tuple(2, &ctx->heap);
    term_put_tuple_element(t, 0, ok ? OK_ATOM : ERROR_ATOM);
    term_put_tuple_element(t, 1, result);
    return t;
}

// --- registration -----------------------------------------------------------

#define NIF(fun)                     \
    static const struct Nif fun##_nif = { \
        .base.type = NIFFunctionType,     \
        .nif_ptr = fun                    \
    }

NIF(nif_start);
NIF(nif_scan);
NIF(nif_scan_stop);
NIF(nif_scan_results);
NIF(nif_gatt);
NIF(nif_gatt_cancel);
NIF(nif_gatt_result);

static const struct
{
    const char *name;
    const struct Nif *nif;
} nifs[] = {
    { "ble:start/0", &nif_start_nif },
    { "ble:scan/2", &nif_scan_nif },
    { "ble:scan_stop/0", &nif_scan_stop_nif },
    { "ble:scan_results/0", &nif_scan_results_nif },
    { "ble:gatt/4", &nif_gatt_nif },
    { "ble:gatt_cancel/0", &nif_gatt_cancel_nif },
    { "ble:gatt_result/0", &nif_gatt_result_nif },
};

static const struct Nif *ble_get_nif(const char *name)
{
    for (size_t i = 0; i < sizeof(nifs) / sizeof(nifs[0]); i++) {
        if (strcmp(nifs[i].name, name) == 0) {
            return nifs[i].nif;
        }
    }
    return NULL;
}

REGISTER_NIF_COLLECTION(avm_ble, NULL, NULL, ble_get_nif)
