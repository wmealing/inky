-module(telega@dialog@types).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new_store/0, store_get/2, store_set/3, encode_store/1, decode_store/1, default_labels/0]).
-export_type([rendered_window/0, dialog_media/0, dialog_button/0, dialog_action/1, show_mode/0, action_event/0, message_input/0, window/4, keyboard_widget/4, widget_ctx/4, widget_result/1, widget_store/0, labels/0, dialog_build_error/0]).
-moduledoc(~" Shared type definitions for the declarative dialog system.

 A dialog is a set of windows; a window is a pure render function plus
 event handlers. See `telega/dialog` for the builder API and the full
 guide.").

-type rendered_window() :: {rendered_window, telega@format:formatted_text(), list(list(dialog_button())), gleam@option:option(dialog_media())}.

-type dialog_media() :: {photo_media, binary(), boolean()} | {video_media, binary(), boolean()} | {animation_media, binary()} | {document_media, binary()}.

-type dialog_button() :: {action_button, binary(), binary()} | {action_arg_button, binary(), binary(), binary()} | {url_button, binary(), binary()} | {web_app_button, binary(), binary()} | {noop_button, binary()}.

-type dialog_action(BBAB) :: {stay, BBAB} | {goto, binary(), BBAB} | {back, BBAB} | {done, BBAB} | {start_sub, binary(), gleam@dict:dict(binary(), binary()), BBAB} | {shown, show_mode(), dialog_action(BBAB)}.

-type show_mode() :: edit_live | resend_on_user_message | always_resend.

-type action_event() :: {action_event, binary(), gleam@option:option(binary())}.

-type message_input() :: {photo_message, list(binary())} | {video_message, binary()} | {voice_message, binary()} | {audio_message, binary()} | {location_message, float(), float()}.

-type window(BBAC, BBAD, BBAE, BBAF) :: {window, binary(), fun((BBAC, telega@context:context(BBAD, BBAE, BBAF)) -> rendered_window()), fun((BBAC, action_event(), telega@context:context(BBAD, BBAE, BBAF)) -> {ok, dialog_action(BBAC)} | {error, BBAE}), gleam@option:option(fun((BBAC, binary(), telega@context:context(BBAD, BBAE, BBAF)) -> {ok, dialog_action(BBAC)} | {error, BBAE})), gleam@option:option(fun((BBAC, message_input(), telega@context:context(BBAD, BBAE, BBAF)) -> {ok, dialog_action(BBAC)} | {error, BBAE})), list(keyboard_widget(BBAC, BBAD, BBAE, BBAF)), gleam@dict:dict(binary(), fun((BBAC, binary(), telega@context:context(BBAD, BBAE, BBAF)) -> {ok, dialog_action(BBAC)} | {error, BBAE})), gleam@option:option(show_mode())}.

-type keyboard_widget(BBAG, BBAH, BBAI, BBAJ) :: {keyboard_widget, binary(), fun((widget_ctx(BBAG, BBAH, BBAI, BBAJ)) -> list(list(dialog_button()))), fun((widget_ctx(BBAG, BBAH, BBAI, BBAJ), binary(), gleam@option:option(binary())) -> {ok, widget_result(BBAG)} | {error, BBAI}), list(binary()), list(binary())}.

-type widget_ctx(BBAK, BBAL, BBAM, BBAN) :: {widget_ctx, BBAK, widget_store(), labels(), telega@context:context(BBAL, BBAM, BBAN)}.

-type widget_result(BBAO) :: {store_updated, widget_store()} | {emit, dialog_action(BBAO)}.

-opaque widget_store() :: {widget_store, gleam@dict:dict(binary(), binary())}.

-type labels() :: {labels, binary(), binary(), binary(), binary(), binary(), binary(), binary(), binary(), binary(), binary(), list(binary()), binary()}.

-type dialog_build_error() :: {duplicate_window_id, binary()} | {unknown_window_reference, binary(), binary()} | {callback_data_too_long, binary(), binary(), integer()} | no_windows | {unknown_initial_window, binary()} | {duplicate_widget_id, binary(), binary()} | {reserved_id_character, binary(), binary()} | {duplicate_sub_dialog_id, binary()} | {unattached_sub_dialog, binary(), binary()}.

-spec new_store() -> widget_store().
new_store() ->
    {widget_store, maps:new()}.

-spec store_get(widget_store(), binary()) -> gleam@option:option(binary()).
store_get(Store, Key) ->
    _pipe = gleam_stdlib:map_get(erlang:element(2, Store), Key),
    gleam@option:from_result(_pipe).

-spec store_set(widget_store(), binary(), binary()) -> widget_store().
store_set(Store, Key, Value) ->
    {widget_store, gleam@dict:insert(erlang:element(2, Store), Key, Value)}.

-spec encode_store(widget_store()) -> binary().
-doc(false).
encode_store(Store) ->
    _pipe = erlang:element(2, Store),
    _pipe@1 = maps:to_list(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun(Entry) ->
        {erlang:element(1, Entry), gleam@json:string(erlang:element(2, Entry))}
    end),
    _pipe@3 = gleam@json:object(_pipe@2),
    gleam@json:to_string(_pipe@3).

-spec decode_store(binary()) -> {ok, widget_store()} | {error, nil}.
-doc(false).
decode_store(Raw) ->
    _pipe = gleam@json:parse(Raw, gleam@dynamic@decode:dict({decoder, fun gleam@dynamic@decode:decode_string/1}, {decoder, fun gleam@dynamic@decode:decode_string/1})),
    _pipe@1 = gleam@result:map(_pipe, fun(_value) ->
        {widget_store, _value}
    end),
    gleam@result:replace_error(_pipe@1, nil).

-spec default_labels() -> labels().
default_labels() ->
    {labels, ~"‹", ~"›", ~"{current}/{total}", ~"● ", ~"○ ", ~"☑ ", ~"☐ ", ~"✓", ~"−", ~"+", [~"Mo", ~"Tu", ~"We", ~"Th", ~"Fr", ~"Sa", ~"Su"], ~"⏳"}.

