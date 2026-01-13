-module(code_lock).
-behaviour(gen_statem).

-define(NAME, code_lock_3).

-export([start_link/2, stop/0]).
-export([button/1, set_lock_button/1, set_code/1]).

-export([init/1, callback_mode/0, terminate/3]).
-export([handle_event/4]).

%% API
start_link(Code, LockButton) ->
    gen_statem:start_link({local, ?NAME}, ?MODULE, {Code, LockButton}, []).

stop() ->
    gen_statem:stop(?NAME).

%% Сделал synchronous (call), чтобы в suspended возвращалась ошибка
button(Button) ->
    gen_statem:call(?NAME, {button, Button}).

set_lock_button(LockButton) ->
    gen_statem:call(?NAME, {set_lock_button, LockButton}).

%% Меняем секретный код (только в open)
set_code(NewCode) ->
    gen_statem:call(?NAME, {set_code, NewCode}).

%% gen_statem callbacks
init({Code, LockButton}) ->
    init({Code, LockButton, #{}});

%% Для тестов:
%% #{clear_timeout => 30000, open_timeout => 10000, suspend_timeout => 10000}
init({Code, LockButton, Opts}) ->
    process_flag(trap_exit, true),
    Data = #{
        code => Code,
        length => length(Code),
        buttons => [],
        fails => 0,
        t_clear => maps:get(clear_timeout, Opts, 30_000),
        t_open => maps:get(open_timeout, Opts, 10_000),
        t_suspend => maps:get(suspend_timeout, Opts, 10_000)
    },
    {ok, {locked, LockButton}, Data}.

callback_mode() ->
    [handle_event_function, state_enter].

%% --------------------
%% State: locked
%% --------------------
handle_event(enter, _OldState, {locked, _}, Data) ->
    do_lock(),
    {keep_state, Data#{buttons := []}};

handle_event(state_timeout, clear, {locked, _}, Data) ->
    {keep_state, Data#{buttons := []}};

handle_event({call, From}, {button, Button}, {locked, LockButton},
    #{code := Code,
        length := Len,
        buttons := Buttons,
        fails := Fails,
        t_clear := ClearMs} = Data) ->
    Buttons1 = Buttons ++ [Button],
    case length(Buttons1) < Len of
        true ->
            {keep_state, Data#{buttons := Buttons1},
                [{state_timeout, ClearMs, clear},
                    {reply, From, ok}]};

        false ->
            %% Введено Len символов => это "попытка"
            case Buttons1 =:= Code of
                true ->
                    {next_state, {open, LockButton},
                        Data#{buttons := [], fails := 0},
                        [{reply, From, ok}]};

                false ->
                    Fails1 = Fails + 1,
                    Data1 = Data#{buttons := [], fails := Fails1},
                    case Fails1 >= 3 of
                        true ->
                            {next_state, {suspended, LockButton},
                                Data1,
                                [{reply, From, {error, suspended}}]};
                        false ->
                            {keep_state, Data1,
                                [{reply, From, {error, wrong_code, 3 - Fails1}}]}
                    end
            end
    end;

handle_event({call, From}, {set_code, _}, {locked, _}, Data) ->
    {keep_state, Data, [{reply, From, {error, not_open}}]};

%% --------------------
%% State: open
%% --------------------
handle_event(enter, _OldState, {open, _}, #{t_open := OpenMs} = Data) ->
    do_unlock(),
    {keep_state, Data#{buttons := [], fails := 0},
        [{state_timeout, OpenMs, lock}]};

handle_event(state_timeout, lock, {open, LockButton}, Data) ->
    {next_state, {locked, LockButton}, Data};

handle_event({call, From}, {button, LockButton}, {open, LockButton}, Data) ->
    {next_state, {locked, LockButton}, Data, [{reply, From, ok}]};

handle_event({call, From}, {button, _}, {open, _}, Data) ->
    {keep_state, Data, [{reply, From, {error, already_open}}]};

handle_event({call, From}, {set_code, NewCode}, {open, _}, Data) ->
    case is_list(NewCode) andalso NewCode =/= [] of
        true ->
            {keep_state,
                Data#{code := NewCode,
                    length := length(NewCode),
                    buttons := [],
                    fails := 0},
                [{reply, From, ok}]};
        false ->
            {keep_state, Data, [{reply, From, {error, bad_code}}]}
    end;

%% --------------------
%% State: suspended
%% --------------------
handle_event(enter, _OldState, {suspended, _}, #{t_suspend := SuspMs} = Data) ->
    do_suspend(SuspMs),
    {keep_state, Data#{buttons := []},
        [{state_timeout, SuspMs, resume}]};

handle_event(state_timeout, resume, {suspended, LockButton}, Data) ->
    {next_state, {locked, LockButton}, Data#{buttons := [], fails := 0}};

handle_event({call, From}, {button, _}, {suspended, _}, Data) ->
    {keep_state, Data, [{reply, From, {error, suspended}}]};

handle_event({call, From}, {set_code, _}, {suspended, _}, Data) ->
    {keep_state, Data, [{reply, From, {error, suspended}}]};

%% --------------------
%% Common events
%% --------------------
handle_event({call, From}, {set_lock_button, NewLockButton},
    {StateName, OldLockButton}, Data) ->
    {next_state, {StateName, NewLockButton}, Data,
        [{reply, From, OldLockButton}]};

%% Fallback
handle_event(_Type, _Event, _State, Data) ->
    {keep_state, Data}.

do_lock() ->
    io:format("Locked~n", []).

do_unlock() ->
    io:format("Open~n", []).

do_suspend(Ms) ->
    io:format("Suspended (~p ms)~n", [Ms]).

terminate(_Reason, {locked, _}, _Data) ->
    ok;
terminate(_Reason, _State, _Data) ->
    do_lock(),
    ok.
