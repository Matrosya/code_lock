-module(code_lock_tests).
-include_lib("eunit/include/eunit.hrl").

start_lock() ->
  %% Укорачиваем таймауты жлдя тестов
  gen_statem:start_link(
    code_lock,
    {[1,2,3], $*, #{clear_timeout => 50, open_timeout => 50, suspend_timeout => 80}},
    []).

wrong_attempt(Pid) ->
  ok = gen_statem:call(Pid, {button, 1}),
  ok = gen_statem:call(Pid, {button, 1}),
  gen_statem:call(Pid, {button, 1}). %% на 3-й кнопке будет ошибка

correct_attempt(Pid) ->
  ok = gen_statem:call(Pid, {button, 1}),
  ok = gen_statem:call(Pid, {button, 2}),
  ok = gen_statem:call(Pid, {button, 3}),
  ok.

suspended_after_three_wrong_test() ->
  {ok, Pid} = start_lock(),
  ?assertMatch({error, wrong_code, 2}, wrong_attempt(Pid)),
  ?assertMatch({error, wrong_code, 1}, wrong_attempt(Pid)),
  ?assertEqual({error, suspended}, wrong_attempt(Pid)),
  {State, _Data} = sys:get_state(Pid),
  ?assertMatch({suspended, _}, State),

  %% Любые нажатия в suspended — ошибка
  ?assertEqual({error, suspended}, gen_statem:call(Pid, {button, 9})),

  %% Ждём авто-возврат в locked
  timer:sleep(120),
  {State2, _Data2} = sys:get_state(Pid),
  ?assertMatch({locked, _}, State2),

  gen_statem:stop(Pid).

change_code_in_open_test() ->
  {ok, Pid} = start_lock(),

  %% Открываем
  correct_attempt(Pid),
  {StateOpen, _} = sys:get_state(Pid),
  ?assertMatch({open, _}, StateOpen),

  %% Меняем код на [9,9,9]
  ?assertEqual(ok, gen_statem:call(Pid, {set_code, [9,9,9]})),

  %% Закрываем lock-кнопкой '*'
  ?assertEqual(ok, gen_statem:call(Pid, {button, $*})),
  {StateLocked, _} = sys:get_state(Pid),
  ?assertMatch({locked, _}, StateLocked),

  %% Старый код теперь не подходит
  ok = gen_statem:call(Pid, {button, 1}),
  ok = gen_statem:call(Pid, {button, 2}),
  ?assertMatch({error, wrong_code, _}, gen_statem:call(Pid, {button, 3})),

  %% Новый код подходит
  ok = gen_statem:call(Pid, {button, 9}),
  ok = gen_statem:call(Pid, {button, 9}),
  ok = gen_statem:call(Pid, {button, 9}),
  {StateOpen2, _} = sys:get_state(Pid),
  ?assertMatch({open, _}, StateOpen2),

  gen_statem:stop(Pid).

set_code_not_open_test() ->
  {ok, Pid} = start_lock(),
  ?assertEqual({error, not_open}, gen_statem:call(Pid, {set_code, [7,7,7]})),
  gen_statem:stop(Pid).
