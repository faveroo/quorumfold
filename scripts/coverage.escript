#!/usr/bin/env escript
%%! -noshell
-mode(compile).
main([]) ->
    code:add_paths(filelib:wildcard("build/dev/erlang/*/ebin")),
    {ok, _} = cover:start(),
    Modules = [quorumfold, 'quorumfold@model', 'quorumfold@input', 'quorumfold@report', quorumfold_io],
    Critical = ['quorumfold@model','quorumfold@input','quorumfold@report'],
    [begin {ok, M} = cover:compile_beam(M) end || M <- Modules],
    ok = eunit:test([votes_test, input_test, majority_property_test], [verbose]),
    Results = [begin
        {ok, {M, {Hit, Miss}}} = cover:analyse(M, coverage, module),
        io:format("~s: ~B hit, ~B missed~n", [M,Hit,Miss]),
        {M,Hit,Miss}
    end || M <- Modules],
    Hits = lists:sum([H || {M,H,_} <- Results, lists:member(M,Critical)]),
    Misses = lists:sum([U || {M,_,U} <- Results, lists:member(M,Critical)]),
    io:format("critical lines ~B/~B (~.2f%)~n", [Hits, Hits+Misses, Hits*100/max(1,Hits+Misses)]),
    case Hits > 0 andalso Hits*100 >= 85*(Hits+Misses) of true -> ok; false -> halt(1) end.
