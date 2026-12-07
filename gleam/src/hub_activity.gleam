//// Whether someone used the Nest Hub between two of cast_sensor's readings:
//// it started or stopped showing something, its player changed state
//// (played, paused), or its volume or mute changed. Inky speaking on it
//// isn't someone: a reading either side showing inky's own clip (media
//// titled "inky", speech) never counts, which also covers the Hub going back
//// to its photo frame afterwards. morning takes it as a sign you're up.
////
//// Written in Gleam, compiled to src/gleam/hub_activity.erl. From Erlang,
//// used(Before, Now): Before none or {some, Reading}, a Reading
//// {reading, Showing, Volume, Muted} with Showing idle, inky or
//// {app, Id, PlayerState} (<<>> without media).

import gleam/float
import gleam/option.{type Option, None, Some}

pub type Showing {
  Idle
  Inky
  App(id: String, player: String)
}

pub type Reading {
  Reading(showing: Showing, volume: Float, muted: Bool)
}

pub fn used(before: Option(Reading), now: Reading) -> Bool {
  case before {
    None -> False
    Some(Reading(showing: Inky, ..)) -> False
    Some(_) if now.showing == Inky -> False
    Some(before) ->
      before.showing != now.showing
      || float.absolute_value(before.volume -. now.volume) >. 0.005
      || before.muted != now.muted
  }
}
