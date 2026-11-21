# avm_ble: the `ble' NIFs (avm_ble.c). esp/Makefile links this directory into
# the AtomVM worktree's components/, where the ESP32 build picks it up.
# WHOLE_ARCHIVE keeps the NIF collection's constructor, which nothing calls.
idf_component_register(
    SRCS "avm_ble.c"
    PRIV_REQUIRES "libatomvm" "avm_sys" "bt" "nvs_flash"
    WHOLE_ARCHIVE
)
