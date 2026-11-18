//// Which of a sensor's alerts to announce, given the ones active now, the
//// ones active at its last reading, and the ones saved from before a
//// restart (inky_sensor_server keeps them in data/alerts/, so a restart
//// doesn't announce again what the user has already heard).
////
//// An alert is announced when it starts: active now, and neither active
//// last time nor restored. One active last time and not now has ended,
//// and its resolution is announced.
////
//// A restored alert is held, quietly, until the sensor reports it again:
//// then it carries on as if there had been no restart. One not reported
//// isn't taken to have ended, since many sensors know little just after
//// they start (the car's battery and fault codes wait for the next
//// session or drive, the iGrill's cook is forgotten), so it is never
//// resolved aloud; the server stops holding it after a while
//// (?RESTORE_GRACE in inky_sensor_server) and it is dropped without a word.
////
//// Written in Gleam, compiled to src/gleam/alert_edges.erl. Keys are any
//// term. From Erlang, changes(Active, Was, Restored), Active being
//// [{Key, Message}], returns {Announce, Resolved, Keys, StillRestored}: the
//// messages to send, the keys whose resolution to send, every key active
//// now, and the restored keys not seen again yet.

import gleam/list

pub fn changes(
  active: List(#(key, message)),
  was: List(key),
  restored: List(key),
) -> #(List(message), List(key), List(key), List(key)) {
  let keys = list.map(active, fn(alert) { alert.0 })
  let announce =
    list.filter_map(active, fn(alert) {
      let #(key, message) = alert
      case list.contains(was, key) || list.contains(restored, key) {
        True -> Error(Nil)
        False -> Ok(message)
      }
    })
  let resolved = list.filter(was, fn(key) { !list.contains(keys, key) })
  let still_restored = list.filter(restored, fn(key) { !list.contains(keys, key) })
  #(announce, resolved, keys, still_restored)
}
