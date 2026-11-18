-module(telega@keyboard).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/1, hear/1, to_markup/1, one_time/1, persistent/1, resized/1, placeholder/2, selected/1, forced_reply/1, row/1, inline_row/1, grid/2, new_inline/1, inline_grid/2, remove/0, single/1, inline_single/1, builder/0, inline_builder/0, button/1, text/2, contact_button/1, contact/2, location_button/1, location/2, web_app_button/2, web_app/3, next_row/1, build/1, inline_button/2, inline_text/3, inline_url_button/2, inline_url/3, inline_web_app_button/2, inline_web_app/3, inline_switch_query_button/2, inline_switch_query/3, inline_copy_text_button/2, inline_copy_text/3, inline_next_row/1, inline_build/1, inline_to_markup/1, poll_button/2, users_button/8, chat_button/12, inline_forced_reply/1, to_inline_markup/1, inline_raw_callback_button/2, inline_switch_query_current_chat_button/2, inline_disabled_button/1, inline_disable/1, filter_inline_keyboard_query/1, new_callback_data/3, set_callback_data_delimiter/2, callback_data_id/1, callback_data_prefix/1, pack_callback/2, unpack_callback/2, string_callback_data/1, int_callback_data/1, bool_callback_data/1]).
-export_type([keyboard/0, keyboard_builder/0, inline_keyboard_builder/0, inline_keyboard/0, keyboard_callback_data/1, keyboard_callback/1]).
-moduledoc(~" # Keyboard Module

 This module provides comprehensive keyboard functionality for Telegram bots, including:
 - Regular reply keyboards with special buttons (contact, location, polls, etc.)
 - Inline keyboards with callback data, URLs, and other interactive elements
 - Helper functions for creating grid layouts and complex keyboard structures
 - Type-safe callback data handling with validation
 - Error handling and validation for Telegram API constraints

 ## Quick Start

 ### Basic Reply Keyboard
 ```gleam
 // Traditional array-based approach
 let keyboard = keyboard.new([
   [keyboard.button(\"Option 1\"), keyboard.button(\"Option 2\")],
   [keyboard.contact_button(\"📞 Share Contact\"), keyboard.location_button(\"📍 Location\")],
 ])
 |> keyboard.one_time()
 |> keyboard.resized()

 // New builder pattern approach (recommended)
 let keyboard = keyboard.builder()
   |> keyboard.text(\"Option 1\")
   |> keyboard.text(\"Option 2\")
   |> keyboard.next_row()
   |> keyboard.contact(\"📞 Share Contact\")
   |> keyboard.location(\"📍 Location\")
   |> keyboard.build()
   |> keyboard.one_time()
   |> keyboard.resized()
 ```

 ### Inline Keyboard with Callbacks
 ```gleam
 let callback_data = keyboard.string_callback_data(\"action\")

 // Traditional approach
 let assert Ok(button) = keyboard.inline_button(\"Click Me\",
   keyboard.pack_callback(callback_data, \"click\"))
 let keyboard = keyboard.new_inline([[
   button,
   keyboard.inline_url_button(\"Visit\", \"https://example.com\"),
 ]])

 // Builder pattern approach (recommended)
 let callback = keyboard.pack_callback(callback_data, \"click\")
 let assert Ok(keyboard) = {
   use builder <- result.try(keyboard.inline_builder()
     |> keyboard.inline_text(\"Click Me\", callback))
   let builder = keyboard.inline_url(builder, \"Visit\", \"https://example.com\")
   Ok(keyboard.inline_build(builder))
 }

 // In your handler:
 let assert Ok(filter) = keyboard.filter_inline_keyboard_query(keyboard)
 ```

 ### Grid Layouts
 ```gleam
 let buttons = [
   keyboard.button(\"1\"), keyboard.button(\"2\"),
   keyboard.button(\"3\"), keyboard.button(\"4\"),
 ]
 let grid_keyboard = keyboard.grid(buttons, 2) // 2x2 grid
 ```

 ## Special Button Types

 - **Contact buttons**: Request user's phone number
 - **Location buttons**: Request user's location
 - **Poll buttons**: Allow users to create polls
 - **Web App buttons**: Launch mini-apps
 - **User/Chat request buttons**: Request access to users or chats

 ## Inline Button Types

 - **Callback buttons**: Execute bot commands with data
 - **URL buttons**: Open external links
 - **Switch inline buttons**: Switch to inline mode
 - **Copy text buttons**: Copy text to clipboard
 - **Web app buttons**: Launch inline web applications

 ## Error Handling

 The module uses Result types for operations that can fail:
 - Callback data validation (max 64 bytes)
 - Inline button creation with validation
 - Filter creation for callback queries

 ## Builder Pattern API

 The keyboard module provides a fluent builder API similar to Grammy/GramIO:

 ### Reply Keyboard Builder
 ```gleam
 let keyboard = keyboard.builder()
   |> keyboard.text(\"Yes\")
   |> keyboard.text(\"No\")
   |> keyboard.next_row()
   |> keyboard.contact(\"📞 Contact\")
   |> keyboard.location(\"📍 Location\")
   |> keyboard.next_row()
   |> keyboard.web_app(\"Open App\", \"https://example.com\")
   |> keyboard.build()
   |> keyboard.one_time()
 ```

 ### Inline Keyboard Builder
 ```gleam
 let callback_data = keyboard.string_callback_data(\"menu\")

 let result = keyboard.inline_builder()
   |> keyboard.inline_text(\"Settings\", keyboard.pack_callback(callback_data, \"settings\"))
   |> result.try(keyboard.inline_text(_, \"About\", keyboard.pack_callback(callback_data, \"about\")))
   |> result.try(fn(builder) {
     let builder = keyboard.inline_next_row(builder)
     let builder = keyboard.inline_url(builder, \"Help\", \"https://help.example.com\")
     Ok(keyboard.inline_build(builder))
   })
 ```

 ## Best Practices

 1. **Use builder pattern** for complex keyboards (recommended over arrays)
 2. **Use typed callback data** for better type safety
 3. **Validate callback data length** before creating buttons
 4. **Use grid layouts** for better UX with many buttons
 5. **Handle Result types** properly when using validation functions
 6. **Use one-time keyboards** for single-use interactions

 ## Advanced Usage Patterns

 ### Dynamic Keyboards
 ```gleam
 // Create keyboards based on data
 pub fn create_user_list_keyboard(users: List(User)) -> InlineKeyboard {
   let user_callback = keyboard.int_callback_data(\"select_user\")
   let buttons = list.filter_map(users, fn(user) {
     let callback = keyboard.pack_callback(user_callback, user.id)
     case keyboard.inline_button(user.name, callback) {
       Ok(button) -> Some(button)
       Error(_) -> None
     }
   })
   keyboard.inline_grid(buttons, 2) // 2 columns
 }
 ```

 ### Pagination Pattern
 ```gleam
 pub fn create_pagination_keyboard(
   current_page: Int,
   total_pages: Int,
 ) -> InlineKeyboard {
   let page_callback = keyboard.int_callback_data(\"page\")
   let buttons = []

   // Build buttons list
   let buttons = case current_page > 1 {
     True -> {
       let prev_callback = keyboard.pack_callback(page_callback, current_page - 1)
       case keyboard.inline_button(\"← Previous\", prev_callback) {
         Ok(prev_btn) -> [prev_btn, ..buttons]
         Error(_) -> buttons
       }
     }
     False -> buttons
   }

   // Add page indicator
   let page_info = int.to_string(current_page) <> \"/\" <> int.to_string(total_pages)
   let info_btn = keyboard.inline_copy_text_button(page_info, page_info)
   let buttons = [info_btn, ..buttons]

   // Add next button
   let buttons = case current_page < total_pages {
     True -> {
       let next_callback = keyboard.pack_callback(page_callback, current_page + 1)
       case keyboard.inline_button(\"Next ->\", next_callback) {
         Ok(next_btn) -> [next_btn, ..buttons]
         Error(_) -> buttons
       }
     }
     False -> buttons
   }

   keyboard.new_inline([list.reverse(buttons)])
 }
 ```

 ### Disabled Buttons and Forced Replies (Bot API 10.3)
 ```gleam
 // A button that is shown but does nothing when pressed
 let keyboard = keyboard.new_inline([[
   keyboard.inline_disabled_button(\"Sold out\"),
   keyboard.inline_disable(buy_button),
 ]])

 // Force the user to reply to the message the keyboard is attached to
 let keyboard = keyboard.new_inline([[button]]) |> keyboard.inline_forced_reply()
 let reply_keyboard = keyboard.new([[keyboard.button(\"Yes\")]]) |> keyboard.forced_reply()
 ```

 ### Error Handling Best Practices
 ```gleam
 // Always handle Result types properly
 case keyboard.inline_button(\"Action\", callback) {
   Ok(button) -> {
     let keyboard = keyboard.inline_single(button)
     reply.with_markup(ctx, \"Choose action:\", keyboard.to_inline_markup(keyboard))
   }
   Error(msg) -> {
     // Log the error and provide fallback
     logging.log(logging.Error, \"Keyboard error: \" <> msg)
     reply.with_text(ctx, \"Sorry, something went wrong.\")
   }
 }
 ```

 ### Performance Tips
 - Use `grid()` and `inline_grid()` for better organization
 - Keep callback data under 64 bytes (validated automatically)
 - Use typed callback data for better type safety
 - Cache callback data configurations to avoid recreation
 - Consider using `one_time()` keyboards for single interactions").

-opaque keyboard() :: {keyboard, list(list(telega@model@types:keyboard_button())), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(binary()), gleam@option:option(boolean()), gleam@option:option(boolean())}.

-opaque keyboard_builder() :: {keyboard_builder, list(list(telega@model@types:keyboard_button())), list(telega@model@types:keyboard_button())}.

-opaque inline_keyboard_builder() :: {inline_keyboard_builder, list(list(telega@model@types:inline_keyboard_button())), list(telega@model@types:inline_keyboard_button())}.

-opaque inline_keyboard() :: {inline_keyboard, list(list(telega@model@types:inline_keyboard_button())), gleam@option:option(boolean())}.

-opaque keyboard_callback_data(AHTA) :: {keyboard_callback_data, binary(), fun((AHTA) -> binary()), fun((binary()) -> {ok, AHTA} | {error, nil}), binary()}.

-type keyboard_callback(AHTB) :: {keyboard_callback, AHTB, binary(), binary(), keyboard_callback_data(AHTB)}.

-spec new(list(list(telega@model@types:keyboard_button()))) -> keyboard().
-doc(~" Create a new reply keyboard from a list of button rows.

 ## Example
 ```gleam
 let keyboard = keyboard.new([
   [keyboard.button(\"Yes\"), keyboard.button(\"No\")],
   [keyboard.button(\"Cancel\")],
 ])
 ```").
new(Buttons) ->
    {keyboard, Buttons, none, none, none, none, none, none}.

-spec hear(keyboard()) -> telega@bot:hears().
-doc(~" Extract button texts from a keyboard for use with `telega.wait_hears()`.
 This is useful for listening to button presses in conversation flows.

 ## Example
 ```gleam
 let keyboard = keyboard.new([[keyboard.button(\"Yes\"), keyboard.button(\"No\")]])
 let hears = keyboard.hear(keyboard)

 use _, text <- telega.wait_hears(ctx:, hears:, or: None, timeout: None)
 case text {
   \"Yes\" -> // handle yes
   \"No\" -> // handle no
   _ -> // handle other
 }
 ```").
hear(Keyboard) ->
    _pipe = erlang:element(2, Keyboard),
    _pipe@1 = gleam@list:flat_map(_pipe, fun(Row) ->
        gleam@list:map(Row, fun(Button) ->
            erlang:element(2, Button)
        end)
    end),
    {hear_texts, _pipe@1}.

-spec to_markup(keyboard()) -> telega@model@types:send_message_reply_markup_parameters().
-doc(~" Build a reply markup for `Message` from a keyboard").
to_markup(Keyboard) ->
    {send_message_reply_reply_keyboard_markup_parameters, {reply_keyboard_markup, erlang:element(2, Keyboard), erlang:element(3, Keyboard), erlang:element(4, Keyboard), erlang:element(5, Keyboard), erlang:element(6, Keyboard), erlang:element(7, Keyboard), erlang:element(8, Keyboard)}}.

-spec one_time(keyboard()) -> keyboard().
-doc(~" Make the keyboard one-time").
one_time(Keyboard) ->
    {keyboard, erlang:element(2, Keyboard), erlang:element(3, Keyboard), erlang:element(4, Keyboard), {some, true}, erlang:element(6, Keyboard), erlang:element(7, Keyboard), erlang:element(8, Keyboard)}.

-spec persistent(keyboard()) -> keyboard().
-doc(~" Make the keyboard persistent").
persistent(Keyboard) ->
    {keyboard, erlang:element(2, Keyboard), {some, true}, erlang:element(4, Keyboard), erlang:element(5, Keyboard), erlang:element(6, Keyboard), erlang:element(7, Keyboard), erlang:element(8, Keyboard)}.

-spec resized(keyboard()) -> keyboard().
-doc(~" Make the keyboard resizable").
resized(Keyboard) ->
    {keyboard, erlang:element(2, Keyboard), erlang:element(3, Keyboard), {some, true}, erlang:element(5, Keyboard), erlang:element(6, Keyboard), erlang:element(7, Keyboard), erlang:element(8, Keyboard)}.

-spec placeholder(keyboard(), binary()) -> keyboard().
-doc(~" Set the placeholder for the input field").
placeholder(Keyboard, Text) ->
    {keyboard, erlang:element(2, Keyboard), erlang:element(3, Keyboard), erlang:element(4, Keyboard), erlang:element(5, Keyboard), {some, Text}, erlang:element(7, Keyboard), erlang:element(8, Keyboard)}.

-spec selected(keyboard()) -> keyboard().
-doc(~" Make the keyboard selective.
 Use this parameter if you want to show the keyboard to specific users only.").
selected(Keyboard) ->
    {keyboard, erlang:element(2, Keyboard), erlang:element(3, Keyboard), erlang:element(4, Keyboard), erlang:element(5, Keyboard), erlang:element(6, Keyboard), {some, true}, erlang:element(8, Keyboard)}.

-spec forced_reply(keyboard()) -> keyboard().
-doc(~" Force the user to reply to the message the keyboard is attached to
 (Bot API 10.3).").
forced_reply(Keyboard) ->
    {keyboard, erlang:element(2, Keyboard), erlang:element(3, Keyboard), erlang:element(4, Keyboard), erlang:element(5, Keyboard), erlang:element(6, Keyboard), erlang:element(7, Keyboard), {some, true}}.

-spec row(list(telega@model@types:keyboard_button())) -> list(telega@model@types:keyboard_button()).
-doc(~" Create a keyboard row from a list of buttons").
row(Buttons) ->
    Buttons.

-spec inline_row(list(telega@model@types:inline_keyboard_button())) -> list(telega@model@types:inline_keyboard_button()).
-doc(~" Create an inline keyboard row from a list of buttons").
inline_row(Buttons) ->
    Buttons.

-spec chunk_list(list(AHTK), integer()) -> list(list(AHTK)).
-doc(~" Split a list into chunks of specified size.

 A size below 1 would make `list.split` hand the whole list back as the
 remainder and this recurse on it forever, so it is read as \"one row\".").
chunk_list(List, Size) ->
    case {List, Size < 1} of
        {[], _} ->
            [];

        {_, true} ->
            [List];

        {_, false} ->
            {Chunk, Rest} = gleam@list:split(List, Size),
            [Chunk | chunk_list(Rest, Size)]
    end.

-spec grid(list(telega@model@types:keyboard_button()), integer()) -> keyboard().
-doc(~" Create a grid keyboard with buttons arranged in rows of specified width.
 This is useful for creating organized layouts with many buttons.

 ## Example
 ```gleam
 let buttons = [
   keyboard.button(\"1\"), keyboard.button(\"2\"), keyboard.button(\"3\"),
   keyboard.button(\"4\"), keyboard.button(\"5\"), keyboard.button(\"6\"),
 ]
 let grid_keyboard = keyboard.grid(buttons, 3) // 3 columns per row
 // Results in: [[1, 2, 3], [4, 5, 6]]
 ```").
grid(Buttons, Columns) ->
    Rows = chunk_list(Buttons, Columns),
    new(Rows).

-spec new_inline(list(list(telega@model@types:inline_keyboard_button()))) -> inline_keyboard().
-doc(~" Create a new inline keyboard from a list of button rows.
 Inline keyboards appear directly below messages and don't replace the user's keyboard.

 ## Example
 ```gleam
 let callback_data = keyboard.string_callback_data(\"action\")
 let assert Ok(callback_btn) = keyboard.inline_button(\"Click\",
   keyboard.pack_callback(callback_data, \"click\"))

 let keyboard = keyboard.new_inline([
   [callback_btn, keyboard.inline_url_button(\"Visit\", \"https://example.com\")],
   [keyboard.inline_copy_text_button(\"Copy\", \"Hello World!\")],
 ])
 ```").
new_inline(Buttons) ->
    {inline_keyboard, Buttons, none}.

-spec inline_grid(list(telega@model@types:inline_keyboard_button()), integer()) -> inline_keyboard().
-doc(~" Create a grid inline keyboard with buttons arranged in rows of specified width").
inline_grid(Buttons, Columns) ->
    Rows = chunk_list(Buttons, Columns),
    new_inline(Rows).

-spec remove() -> telega@model@types:send_message_reply_markup_parameters().
-doc(~" Remove keyboard markup - useful for hiding keyboards").
remove() ->
    {send_message_reply_remove_keyboard_markup_parameters, {reply_keyboard_remove, true, none}}.

-spec single(telega@model@types:keyboard_button()) -> keyboard().
-doc(~" Create a single-button keyboard").
single(Button) ->
    new([[Button]]).

-spec inline_single(telega@model@types:inline_keyboard_button()) -> inline_keyboard().
-doc(~" Create a single-button inline keyboard").
inline_single(Button) ->
    new_inline([[Button]]).

-spec builder() -> keyboard_builder().
-doc(~" Create a new keyboard builder for method chaining.
 This provides a more ergonomic API for building complex keyboards.

 ## Example
 ```gleam
 let keyboard = keyboard.builder()
   |> keyboard.text(\"Option 1\")
   |> keyboard.text(\"Option 2\")
   |> keyboard.next_row()
   |> keyboard.text(\"Cancel\")
   |> keyboard.build()
 ```").
builder() ->
    {keyboard_builder, [], []}.

-spec inline_builder() -> inline_keyboard_builder().
-doc(~" Create a new inline keyboard builder for method chaining.
 This provides a more ergonomic API for building complex inline keyboards.

 ## Example
 ```gleam
 let callback_data = keyboard.string_callback_data(\"action\")
 let keyboard = keyboard.inline_builder()
   |> keyboard.inline_text(\"Button 1\", keyboard.pack_callback(callback_data, \"btn1\"))
   |> keyboard.inline_text(\"Button 2\", keyboard.pack_callback(callback_data, \"btn2\"))
   |> keyboard.inline_next_row()
   |> keyboard.inline_url(\"Visit\", \"https://example.com\")
   |> keyboard.inline_build()
 ```").
inline_builder() ->
    {inline_keyboard_builder, [], []}.

-spec button(binary()) -> telega@model@types:keyboard_button().
-doc(~" Create a new keyboard button").
button(Text) ->
    {keyboard_button, Text, none, none, none, none, none, none, none, none, none}.

-spec text(keyboard_builder(), binary()) -> keyboard_builder().
-doc(~" Add a text button to the current row of the keyboard builder.").
text(Builder, Text) ->
    Button = button(Text),
    {keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec contact_button(binary()) -> telega@model@types:keyboard_button().
-doc(~" Create a button that requests the user's contact information.
 When pressed, the user will be prompted to share their phone number.

 ## Example
 ```gleam
 let contact_btn = keyboard.contact_button(\"📞 Share Contact\")
 let keyboard = keyboard.single(contact_btn)
 ```").
contact_button(Text) ->
    _record = button(Text),
    {keyboard_button, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), {some, true}, erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record)}.

-spec contact(keyboard_builder(), binary()) -> keyboard_builder().
-doc(~" Add a contact request button to the current row of the keyboard builder.").
contact(Builder, Text) ->
    Button = contact_button(Text),
    {keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec location_button(binary()) -> telega@model@types:keyboard_button().
-doc(~" Create a button that requests the user's location.
 When pressed, the user will be prompted to share their current location.

 ## Example
 ```gleam
 let location_btn = keyboard.location_button(\"📍 Share Location\")
 let keyboard = keyboard.single(location_btn)
 ```").
location_button(Text) ->
    _record = button(Text),
    {keyboard_button, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), {some, true}, erlang:element(10, _record), erlang:element(11, _record)}.

-spec location(keyboard_builder(), binary()) -> keyboard_builder().
-doc(~" Add a location request button to the current row of the keyboard builder.").
location(Builder, Text) ->
    Button = location_button(Text),
    {keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec web_app_button(binary(), binary()) -> telega@model@types:keyboard_button().
-doc(~" Create a new web app button").
web_app_button(Text, Url) ->
    _record = button(Text),
    {keyboard_button, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), {some, {web_app_info, Url}}}.

-spec web_app(keyboard_builder(), binary(), binary()) -> keyboard_builder().
-doc(~" Add a web app button to the current row of the keyboard builder.").
web_app(Builder, Text, Url) ->
    Button = web_app_button(Text, Url),
    {keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec next_row(keyboard_builder()) -> keyboard_builder().
-doc(~" Start a new row in the keyboard builder.").
next_row(Builder) ->
    case erlang:element(3, Builder) of
        [] ->
            Builder;

        _ ->
            New_row = lists:reverse(erlang:element(3, Builder)),
            {keyboard_builder, [New_row | erlang:element(2, Builder)], []}
    end.

-spec build(keyboard_builder()) -> keyboard().
-doc(~" Build the final keyboard from the builder.").
build(Builder) ->
    Final_builder = case erlang:element(3, Builder) of
        [] ->
            Builder;

        _ ->
            next_row(Builder)
    end,
    All_rows = lists:reverse(erlang:element(2, Final_builder)),
    new(All_rows).

-spec validate_callback_data(binary()) -> {ok, nil} | {error, binary()}.
-doc(~" Validate callback data according to Telegram API limits").
validate_callback_data(Data) ->
    Byte_length = erlang:byte_size(Data),
    case (Byte_length > 64) orelse (Byte_length < 1) of
        true ->
            {error, <<<<"Callback data must be 1-64 bytes long, got "/utf8, (erlang:integer_to_binary(Byte_length))/binary>>/binary, " bytes"/utf8>>};

        false ->
            {ok, nil}
    end.

-spec inline_button(binary(), keyboard_callback(any())) -> {ok, telega@model@types:inline_keyboard_button()} | {error, binary()}.
-doc(~" Create a new inline button with callback data").
inline_button(Text, Callback_data) ->
    case validate_callback_data(erlang:element(4, Callback_data)) of
        {ok, _} ->
            {ok, {inline_keyboard_button, Text, none, none, none, {some, erlang:element(4, Callback_data)}, none, none, none, none, none, none, none, none, none}};

        {error, Msg} ->
            {error, Msg}
    end.

-spec inline_text(inline_keyboard_builder(), binary(), keyboard_callback(any())) -> {ok, inline_keyboard_builder()} | {error, binary()}.
-doc(~" Add an inline text button with callback data to the current row.").
inline_text(Builder, Text, Callback) ->
    case inline_button(Text, Callback) of
        {ok, Button} ->
            {ok, {inline_keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}};

        {error, Msg} ->
            {error, Msg}
    end.

-spec inline_url_button(binary(), binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create an inline URL button").
inline_url_button(Text, Url) ->
    {inline_keyboard_button, Text, none, none, {some, Url}, none, none, none, none, none, none, none, none, none, none}.

-spec inline_url(inline_keyboard_builder(), binary(), binary()) -> inline_keyboard_builder().
-doc(~" Add an inline URL button to the current row.").
inline_url(Builder, Text, Url) ->
    Button = inline_url_button(Text, Url),
    {inline_keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec inline_web_app_button(binary(), binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create an inline web app button").
inline_web_app_button(Text, Url) ->
    {inline_keyboard_button, Text, none, none, none, none, {some, {web_app_info, Url}}, none, none, none, none, none, none, none, none}.

-spec inline_web_app(inline_keyboard_builder(), binary(), binary()) -> inline_keyboard_builder().
-doc(~" Add an inline web app button to the current row.").
inline_web_app(Builder, Text, Url) ->
    Button = inline_web_app_button(Text, Url),
    {inline_keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec inline_switch_query_button(binary(), binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create an inline switch query button").
inline_switch_query_button(Text, Query) ->
    {inline_keyboard_button, Text, none, none, none, none, none, none, {some, Query}, none, none, none, none, none, none}.

-spec inline_switch_query(inline_keyboard_builder(), binary(), binary()) -> inline_keyboard_builder().
-doc(~" Add an inline switch query button to the current row.").
inline_switch_query(Builder, Text, Query) ->
    Button = inline_switch_query_button(Text, Query),
    {inline_keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec inline_copy_text_button(binary(), binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create an inline copy text button").
inline_copy_text_button(Text, Copy_text) ->
    {inline_keyboard_button, Text, none, none, none, none, none, none, none, none, none, {some, {copy_text_button, Copy_text}}, none, none, none}.

-spec inline_copy_text(inline_keyboard_builder(), binary(), binary()) -> inline_keyboard_builder().
-doc(~" Add an inline copy text button to the current row.").
inline_copy_text(Builder, Text, Copy_text) ->
    Button = inline_copy_text_button(Text, Copy_text),
    {inline_keyboard_builder, erlang:element(2, Builder), [Button | erlang:element(3, Builder)]}.

-spec inline_next_row(inline_keyboard_builder()) -> inline_keyboard_builder().
-doc(~" Start a new row in the inline keyboard builder.").
inline_next_row(Builder) ->
    case erlang:element(3, Builder) of
        [] ->
            Builder;

        _ ->
            New_row = lists:reverse(erlang:element(3, Builder)),
            {inline_keyboard_builder, [New_row | erlang:element(2, Builder)], []}
    end.

-spec inline_build(inline_keyboard_builder()) -> inline_keyboard().
-doc(~" Build the final inline keyboard from the builder.").
inline_build(Builder) ->
    Final_builder = case erlang:element(3, Builder) of
        [] ->
            Builder;

        _ ->
            inline_next_row(Builder)
    end,
    All_rows = lists:reverse(erlang:element(2, Final_builder)),
    new_inline(All_rows).

-spec inline_to_markup(inline_keyboard()) -> telega@model@types:send_message_reply_markup_parameters().
-doc(~" Build a reply markup for `Message` from an inline keyboard").
inline_to_markup(Keyboard) ->
    {send_message_reply_inline_keyboard_markup_parameters, {inline_keyboard_markup, erlang:element(2, Keyboard), erlang:element(3, Keyboard)}}.

-spec poll_button(binary(), gleam@option:option(binary())) -> telega@model@types:keyboard_button().
-doc(~" Create a button that requests poll creation").
poll_button(Text, Poll_type) ->
    _record = button(Text),
    {keyboard_button, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), {some, {keyboard_button_poll_type, Poll_type}}, erlang:element(11, _record)}.

-spec users_button(binary(), integer(), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(integer()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean())) -> telega@model@types:keyboard_button().
-doc(~" Create a button that requests users to be shared").
users_button(Text, Request_id, User_is_bot, User_is_premium, Max_quantity, Request_name, Request_username, Request_photo) ->
    _record = button(Text),
    {keyboard_button, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), {some, {keyboard_button_request_users, Request_id, User_is_bot, User_is_premium, Max_quantity, Request_name, Request_username, Request_photo}}, erlang:element(6, _record), erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record)}.

-spec chat_button(binary(), integer(), boolean(), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(telega@model@types:chat_administrator_rights()), gleam@option:option(telega@model@types:chat_administrator_rights()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean()), gleam@option:option(boolean())) -> telega@model@types:keyboard_button().
-doc(~" Create a button that requests a chat to be shared").
chat_button(Text, Request_id, Chat_is_channel, Chat_is_forum, Chat_has_username, Chat_is_created, User_administrator_rights, Bot_administrator_rights, Bot_is_member, Request_title, Request_username, Request_photo) ->
    _record = button(Text),
    {keyboard_button, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, {keyboard_button_request_chat, Request_id, Chat_is_channel, Chat_is_forum, Chat_has_username, Chat_is_created, User_administrator_rights, Bot_administrator_rights, Bot_is_member, Request_title, Request_username, Request_photo}}, erlang:element(7, _record), erlang:element(8, _record), erlang:element(9, _record), erlang:element(10, _record), erlang:element(11, _record)}.

-spec inline_forced_reply(inline_keyboard()) -> inline_keyboard().
-doc(~" Force the user to reply to the message the inline keyboard is attached to
 (Bot API 10.3).").
inline_forced_reply(Keyboard) ->
    {inline_keyboard, erlang:element(2, Keyboard), {some, true}}.

-spec to_inline_markup(inline_keyboard()) -> telega@model@types:send_message_reply_markup_parameters().
-doc(~" Build a reply markup for `Message` from an inline keyboard").
to_inline_markup(Keyboard) ->
    {send_message_reply_inline_keyboard_markup_parameters, {inline_keyboard_markup, erlang:element(2, Keyboard), erlang:element(3, Keyboard)}}.

-spec inline_raw_callback_button(binary(), binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create a new inline button with raw string callback data.
 Unlike `inline_button`, no typed `KeyboardCallback` packing or validation
 is performed — the string is used as-is.").
inline_raw_callback_button(Text, Callback_data) ->
    {inline_keyboard_button, Text, none, none, none, {some, Callback_data}, none, none, none, none, none, none, none, none, none}.

-spec inline_switch_query_current_chat_button(binary(), binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create an inline switch query current chat button").
inline_switch_query_current_chat_button(Text, Query) ->
    {inline_keyboard_button, Text, none, none, none, none, none, none, none, {some, Query}, none, none, none, none, none}.

-spec inline_disabled_button(binary()) -> telega@model@types:inline_keyboard_button().
-doc(~" Create a disabled inline button (Bot API 10.3). The button is shown, but
 pressing it does nothing and no callback query is sent.

 ## Example
 ```gleam
 keyboard.new_inline([[keyboard.inline_disabled_button(\"Sold out\")]])
 ```").
inline_disabled_button(Text) ->
    {inline_keyboard_button, Text, none, none, none, none, none, none, none, none, none, none, none, none, {some, disabled_button}}.

-spec inline_disable(telega@model@types:inline_keyboard_button()) -> telega@model@types:inline_keyboard_button().
-doc(~" Disable an existing inline button (Bot API 10.3). The button keeps its text
 and loses its action.").
inline_disable(Button) ->
    {inline_keyboard_button, erlang:element(2, Button), erlang:element(3, Button), erlang:element(4, Button), erlang:element(5, Button), erlang:element(6, Button), erlang:element(7, Button), erlang:element(8, Button), erlang:element(9, Button), erlang:element(10, Button), erlang:element(11, Button), erlang:element(12, Button), erlang:element(13, Button), erlang:element(14, Button), {some, disabled_button}}.

-spec escape_regex(binary()) -> binary().
-doc(~" Escape the regex metacharacters in a literal payload.").
escape_regex(Literal) ->
    _pipe = Literal,
    _pipe@1 = gleam@string:to_graphemes(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun(Grapheme) ->
        case Grapheme of
            ~"\\" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"^" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"$" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"." ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"|" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"?" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"*" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"+" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"(" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~")" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"[" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"]" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"{" ->
                <<"\\"/utf8, Grapheme/binary>>;

            ~"}" ->
                <<"\\"/utf8, Grapheme/binary>>;

            _ ->
                Grapheme
        end
    end),
    erlang:list_to_binary(_pipe@2).

-spec filter_inline_keyboard_query(inline_keyboard()) -> {ok, telega@bot:callback_query_filter()} | {error, binary()}.
-doc(~" Create a filter for inline keyboard callback queries.
 This filter can be used with `telega.wait_callback_query()` to only listen
 for callbacks from buttons in this specific keyboard.

 ## Example
 ```gleam
 let callback_data = keyboard.string_callback_data(\"action\")
 let assert Ok(button1) = keyboard.inline_button(\"Yes\",
   keyboard.pack_callback(callback_data, \"yes\"))
 let assert Ok(button2) = keyboard.inline_button(\"No\",
   keyboard.pack_callback(callback_data, \"no\"))

 let keyboard = keyboard.new_inline([[button1, button2]])
 let assert Ok(filter) = keyboard.filter_inline_keyboard_query(keyboard)

 // In your handler:
 use ctx, payload, query_id <- telega.wait_callback_query(
   ctx:, filter:, or: None, timeout: None
 )
 let assert Ok(callback) = keyboard.unpack_callback(payload, callback_data)
 ```

 ## Errors
 - Returns `Error` if the keyboard has no callback buttons
 - Returns `Error` if the callback data creates an invalid regex pattern").
filter_inline_keyboard_query(Keyboard) ->
    Options = begin
        _pipe = erlang:element(2, Keyboard),
        _pipe@1 = gleam@list:flat_map(_pipe, fun(Row) ->
            gleam@list:map(Row, fun(Button) ->
                erlang:element(6, Button)
            end)
        end),
        _pipe@2 = gleam@option:values(_pipe@1),
        _pipe@3 = gleam@list:map(_pipe@2, fun escape_regex/1),
        gleam@string:join(_pipe@3, ~"|")
    end,
    case Options of
        ~"" ->
            {error, ~"No callback data found in keyboard"};

        _ ->
            case gleam@regexp:from_string(<<<<"^("/utf8, Options/binary>>/binary, ")$"/utf8>>) of
                {ok, Re} ->
                    {ok, {callback_query_filter, Re}};

                {error, _} ->
                    {error, ~"Invalid regex pattern from callback data"}
            end
    end.

-spec new_callback_data(binary(), fun((AHUS) -> binary()), fun((binary()) -> {ok, AHUS} | {error, nil})) -> keyboard_callback_data(AHUS).
-doc(~" Create a new callback data configuration for inline keyboard buttons.
 This defines how data is serialized/deserialized when buttons are pressed.

 ## Parameters
 - `id`: Unique identifier for this callback type
 - `serialize`: Function to convert your data to a string
 - `deserialize`: Function to convert string back to your data

 ## Example
 ```gleam
 // For custom enum types
 pub type Action {
   Save
   Delete
   Edit
 }

 let action_callback = keyboard.new_callback_data(
   id: \"action\",
   serialize: fn(action) {
     case action {
       Save -> \"save\"
       Delete -> \"delete\"
       Edit -> \"edit\"
     }
   },
   deserialize: fn(str) {
     case str {
       \"save\" -> Save
       \"delete\" -> Delete
       _ -> Edit
     }
   }
 )
 ```").
new_callback_data(Id, Serialize, Deserialize) ->
    {keyboard_callback_data, Id, Serialize, Deserialize, ~":"}.

-spec set_callback_data_delimiter(keyboard_callback_data(AHUW), binary()) -> keyboard_callback_data(AHUW).
-doc(~" Change the delimiter for the callback data, useful if you need to use `:` in the id").
set_callback_data_delimiter(Data, Delimiter) ->
    {keyboard_callback_data, erlang:element(2, Data), erlang:element(3, Data), erlang:element(4, Data), Delimiter}.

-spec callback_data_id(keyboard_callback_data(any())) -> binary().
-doc(~" The id a callback data factory tags its payloads with.").
callback_data_id(Callback_data) ->
    erlang:element(2, Callback_data).

-spec callback_data_prefix(keyboard_callback_data(any())) -> binary().
-doc(~" The literal prefix every payload built by this factory starts with —
 `id <> delimiter`. `router.on_callback_data` registers a `Prefix` route on
 it, so the two agree on what a factory's payloads look like.").
callback_data_prefix(Callback_data) ->
    <<(erlang:element(2, Callback_data))/binary, (erlang:element(5, Callback_data))/binary>>.

-spec pack_callback(keyboard_callback_data(AHVD), AHVD) -> keyboard_callback(AHVD).
-doc(~" Pack callback data into a callback").
pack_callback(Callback_data, Data) ->
    Payload = <<<<(erlang:element(2, Callback_data))/binary, (erlang:element(5, Callback_data))/binary>>/binary, ((erlang:element(3, Callback_data))(Data))/binary>>,
    {keyboard_callback, Data, erlang:element(2, Callback_data), Payload, Callback_data}.

-spec unpack_callback(binary(), keyboard_callback_data(AHVG)) -> {ok, keyboard_callback(AHVG)} | {error, nil}.
-doc(~" Unpack payload into a callback
 Unpack payload into a callback.

 Fails when the payload belongs to a different callback id, or when its data
 does not decode — both used to succeed, handing back another button's
 argument or a `0`/`False` stand-in for garbage.").
unpack_callback(Payload, Callback_data) ->
    gleam@result:'try'(gleam@string:split_once(Payload, erlang:element(5, Callback_data)), fun(_use0) ->
        {Id, Data} = _use0,
        gleam@bool:guard(Id /= erlang:element(2, Callback_data), {error, nil}, fun() ->
            gleam@result:'try'((erlang:element(4, Callback_data))(Data), fun(Data@1) ->
                {ok, {keyboard_callback, Data@1, Id, Payload, Callback_data}}
            end)
        end)
    end).

-spec string_callback_data(binary()) -> keyboard_callback_data(binary()).
-doc(~" Create a simple string callback data configuration.
 This is the most common type for simple string-based callbacks.

 ## Example
 ```gleam
 let callback_data = keyboard.string_callback_data(\"action\")
 let callback = keyboard.pack_callback(callback_data, \"delete_user\")
 let assert Ok(button) = keyboard.inline_button(\"Delete\", callback)

 // In your callback handler:
 let assert Ok(unpacked) = keyboard.unpack_callback(payload, callback_data)
 case unpacked.data {
   \"delete_user\" -> // handle deletion
   _ -> // handle other actions
 }
 ```").
string_callback_data(Id) ->
    new_callback_data(Id, fun gleam@function:identity/1, fun(_value) ->
        {ok, _value}
    end).

-spec int_callback_data(binary()) -> keyboard_callback_data(integer()).
-doc(~" Create an integer callback data configuration.
 Useful for pagination, user IDs, or any numeric data.

 ## Example
 ```gleam
 let page_callback = keyboard.int_callback_data(\"page\")
 let next_page = keyboard.pack_callback(page_callback, 2)
 let assert Ok(button) = keyboard.inline_button(\"Next ->\", next_page)

 // In your callback handler:
 let assert Ok(unpacked) = keyboard.unpack_callback(payload, page_callback)
 let page_number = unpacked.data // Int
 ```").
int_callback_data(Id) ->
    new_callback_data(Id, fun erlang:integer_to_binary/1, fun gleam_stdlib:parse_int/1).

-spec deserialize_bool(binary()) -> {ok, boolean()} | {error, nil}.
deserialize_bool(Data) ->
    case Data of
        ~"true" ->
            {ok, true};

        ~"false" ->
            {ok, false};

        _ ->
            {error, nil}
    end.

-spec serialize_bool(boolean()) -> binary().
serialize_bool(Data) ->
    case Data of
        true ->
            ~"true";

        false ->
            ~"false"
    end.

-spec bool_callback_data(binary()) -> keyboard_callback_data(boolean()).
-doc(~" Create a boolean callback data configuration.
 Useful for toggle buttons, settings, or yes/no choices.

 ## Example
 ```gleam
 let toggle_callback = keyboard.bool_callback_data(\"notifications\")
 let enable_btn = keyboard.pack_callback(toggle_callback, True)
 let disable_btn = keyboard.pack_callback(toggle_callback, False)

 let assert Ok(enable) = keyboard.inline_button(\"🔔 Enable\", enable_btn)
 let assert Ok(disable) = keyboard.inline_button(\"🔕 Disable\", disable_btn)

 // In your callback handler:
 let assert Ok(unpacked) = keyboard.unpack_callback(payload, toggle_callback)
 case unpacked.data {
   True -> // enable notifications
   False -> // disable notifications
 }
 ```").
bool_callback_data(Id) ->
    new_callback_data(Id, fun serialize_bool/1, fun deserialize_bool/1).

