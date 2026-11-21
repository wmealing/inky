-module(esp_job_sys).

%% An ESP job (esp_job): how the node itself is doing, and its pins.
%%
%%   /esp call esp_job_sys info
%%   /esp call esp_job_sys gpio_read 9         a pin's level, 0 or 1
%%   /esp call esp_job_sys loaded               the modules in its memory
%%
%% Runs on AtomVM only.

-behaviour(esp_job).

-export([describe/0, info/0, gpio_read/1, loaded/0]).

describe() -> <<"the node's memory, uptime, Wi-Fi, processes; gpio_read/1, loaded/0">>.

info() ->
    Rssi = case network:sta_rssi() of
               {ok, R} -> R;
               _ -> undefined
           end,
    #{free_heap => erlang:system_info(esp32_free_heap_size),
      min_free_heap => erlang:system_info(esp32_minimum_free_size),
      uptime_s => erlang:monotonic_time(second),
      processes => erlang:system_info(process_count),
      wifi_rssi => Rssi,
      chip => erlang:system_info(esp32_chip_info)}.

gpio_read(Pin) when is_integer(Pin) ->
    ok = gpio:set_pin_mode(Pin, input),
    case gpio:digital_read(Pin) of
        high -> 1;
        low -> 0
    end.

loaded() ->
    lists:sort(code:all_loaded()).
