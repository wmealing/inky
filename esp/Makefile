# The inky ESP: an ESP32-C6 running AtomVM, a Bluetooth ear and probe for
# inky (esp_link on the NUC). Run from the Mac with the board on USB.
#
#   make -C esp vm         build AtomVM with the `ble' NIFs (avm_ble/); again after
#                          changing avm_ble/, sdkconfig.inky or partitions.csv
#   make -C esp flash-vm   flash the bootloader, partitions, the VM and boot.avm
#   make -C esp app        build main.avm from app/ and config/secrets.config
#   make -C esp flash      flash main.avm (the usual loop: app changes only)
#   make -C esp monitor    the serial console (Ctrl-] quits)
#
# The VM is built in its own git worktree of the AtomVM checkout (ATOMVM),
# so the build's rewritten sdkconfig and partition table never touch that
# checkout: avm_ble is linked into the worktree's components/, partitions.csv
# copied over its own, and sdkconfig.inky appended to its sdkconfig defaults.
# boot.avm (AtomVM's libraries) and packbeam come from the worktree's
# generic_unix build. Needs ESP-IDF in IDF_PATH (install.sh esp32c6 done).
#
# config/secrets.config (gitignored; copy secrets.config.example) holds the
# Wi-Fi network, inky's address and the link token; `make app` writes it into
# app/src/esp_secrets.erl (gitignored), so it lives only in the image.

ATOMVM_SRC ?= $(HOME)/Projects/erlang/AtomVM
ATOMVM_REF ?= 0220c78e
ATOMVM     ?= $(HOME)/esp/atomvm-inky
IDF_PATH   ?= $(HOME)/esp/esp-idf
PORT       ?= /dev/cu.usbmodem1101
# partitions.csv's
BOOT_AVM_OFFSET = 0x310000
MAIN_AVM_OFFSET = 0x390000

ESP32    = $(ATOMVM)/src/platforms/esp32
PACKBEAM = $(ATOMVM)/build/tools/packbeam/packbeam
IDF      = . $(IDF_PATH)/export.sh >/dev/null && cd $(ESP32) && idf.py
HERE     := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))

.PHONY: vm flash-vm app flash monitor clean

$(ATOMVM):
	git -C $(ATOMVM_SRC) worktree add --detach $(ATOMVM) $(ATOMVM_REF)

$(PACKBEAM): | $(ATOMVM)
	cmake -S $(ATOMVM) -B $(ATOMVM)/build -G Ninja
	cmake --build $(ATOMVM)/build --target PackBEAM esp32boot

vm: $(PACKBEAM)
	ln -sfn $(HERE)/avm_ble $(ESP32)/components/avm_ble
	cp $(HERE)/partitions.csv $(ESP32)/partitions.csv
	git -C $(ATOMVM) checkout -- src/platforms/esp32/sdkconfig.defaults.in
	cat $(HERE)/sdkconfig.inky >> $(ESP32)/sdkconfig.defaults.in
	@# A changed sdkconfig.inky only takes effect on a fresh sdkconfig.
	if [ ! -f $(ESP32)/sdkconfig ] || [ $(HERE)/sdkconfig.inky -nt $(ESP32)/sdkconfig ]; then \
	  rm -f $(ESP32)/sdkconfig; $(IDF) set-target esp32c6; fi
	$(IDF) build

# AtomVM's build adds boot.avm to `idf.py flash' only for its own partition
# layouts (GetBootAVM.cmake), so it is flashed here, at partitions.csv's.
flash-vm:
	$(IDF) -p $(PORT) flash
	esptool --chip esp32c6 --port $(PORT) --baud 921600 write-flash $(BOOT_AVM_OFFSET) \
	  $(ATOMVM)/build/libs/esp32boot/esp32boot.avm

app: app/src/esp_secrets.erl
	cd app && gleam export erlang-shipment
	$(PACKBEAM) create -s inky_esp app/build/main.avm \
	  app/build/erlang-shipment/*/ebin/*.beam
	@ls -l app/build/main.avm

app/src/esp_secrets.erl: config/secrets.config
	erl -noshell -eval ' \
	  {ok, Terms} = file:consult("config/secrets.config"), \
	  Get = fun(K) -> case proplists:get_value(K, Terms) of \
	          undefined -> io:format("secrets.config has no ~p~n", [K]), halt(1); \
	          V -> V end end, \
	  Fun = fun(K) -> io_lib:format("~p() -> ~p.~n", [K, Get(K)]) end, \
	  Keys = [ssid, psk, name, inky_host, inky_port, token], \
	  ok = file:write_file("$@", ["%% Written by esp/Makefile from config/secrets.config. Not in git.\n", \
	                              "-module(esp_secrets).\n-export([", \
	                              lists:join(", ", [io_lib:format("~p/0", [K]) || K <- Keys]), "]).\n", \
	                              [Fun(K) || K <- Keys]]), \
	  halt().'

config/secrets.config:
	@echo "Copy config/secrets.config.example to config/secrets.config and fill it in." >&2; exit 1

flash: app
	esptool --chip esp32c6 --port $(PORT) --baud 921600 write-flash $(MAIN_AVM_OFFSET) app/build/main.avm

monitor:
	$(IDF) -p $(PORT) monitor

clean:
	rm -rf app/build app/src/esp_secrets.erl
