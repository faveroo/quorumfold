-module(quorumfold_io).
-include_lib("kernel/include/file.hrl").
-export([args/0, now_seconds/0, read_regular/1, strict_json/1]).

-define(MAX_BYTES, 1048576).
-define(MAX_DEPTH, 16).

args() ->
    Plain = init:get_plain_arguments(),
    UserArgs = case {init:get_argument(escript), Plain} of
        {{ok, _}, [_Script | Tail]} -> Tail;
        _ -> Plain
    end,
    [unicode:characters_to_binary(Arg) || Arg <- UserArgs].

now_seconds() -> erlang:system_time(second).

read_regular(Path) ->
    case file:read_link_info(Path) of
        {ok, #file_info{type = regular, size = Size}} when Size =< ?MAX_BYTES ->
            case file:open(Path, [read, raw, binary]) of
                {ok, File} ->
                    try read_limited(File) after file:close(File) end;
                {error, _} -> {error, <<"unreadable_snapshot">>}
            end;
        {ok, #file_info{type = regular}} -> {error, <<"snapshot_too_large">>};
        _ -> {error, <<"expected_regular_file">>}
    end.

read_limited(File) ->
    case file:read(File, ?MAX_BYTES + 1) of
        {ok, Bin} when byte_size(Bin) =< ?MAX_BYTES -> {ok, Bin};
        {ok, _} -> {error, <<"snapshot_too_large">>};
        eof -> {error, <<"empty_snapshot">>};
        {error, _} -> {error, <<"unreadable_snapshot">>}
    end.

%% Parent accumulators carry container depth. Object keys stay binaries.
strict_json(Bin) when byte_size(Bin) =< ?MAX_BYTES ->
    Decoders = #{
        object_start => fun(Parent) -> enter(Parent, #{}) end,
        object_push => fun add_field/3,
        object_finish => fun({_, Fields}, Parent) -> {Fields, Parent} end,
        array_start => fun(Parent) -> enter(Parent, {0, []}) end,
        array_push => fun add_item/2,
        array_finish => fun({_, {_, Items}}, Parent) -> {lists:reverse(Items), Parent} end,
        integer => fun(B) when byte_size(B) =< 20 -> binary_to_integer(B) end,
        float => fun(B) when byte_size(B) =< 48 -> binary_to_float(B) end
    },
    try
        {Value, _, Rest} = json:decode(Bin, {0, undefined}, Decoders),
        <<>> = string:trim(Rest, both, " \t\r\n"),
        {ok, Value}
    catch error:_ -> {error, <<"invalid_or_excessive_json">>}
    end;
strict_json(_) -> {error, <<"snapshot_too_large">>}.

enter({Depth, _}, Contents) when Depth < ?MAX_DEPTH -> {Depth + 1, Contents}.

add_field(Key, Value, {Depth, Fields}) when map_size(Fields) < 64, not is_map_key(Key, Fields) ->
    {Depth, Fields#{Key => Value}}.

add_item(Value, {Depth, {Count, Items}}) when Count < 4096 ->
    {Depth, {Count + 1, [Value | Items]}}.
