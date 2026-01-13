PS C:\Users\Vladimir\Desktop\Статы\Erlang\code_lock_project\code_lock> rebar3 eunit
===> Verifying dependencies...
===> Analyzing applications...
===> Compiling code_lock
===> Performing EUnit tests...
...
Finished in 0.205 seconds
3 tests, 0 failures
PS C:\Users\Vladimir\Desktop\Статы\Erlang\code_lock_project\code_lock> rebar3 shell                               
===> Verifying dependencies...
===> Analyzing applications...
===> Compiling code_lock
Erlang/OTP 28 [erts-16.1] [source] [64-bit] [smp:8:8] [ds:8:8:10] [async-threads:1] [jit:ns]

===> Booted code_lock
Eshell V16.1 (press Ctrl+G to abort, type help(). for help)
1> {ok,_} = code_lock:start_link([1,2,3], $*).
Locked
{ok,<0.170.0>}
2> code_lock:button(1).
ok
3> code_lock:button(1).
ok
4> code_lock:button(1).
{error,wrong_code,2}
5> code_lock:button(1).
ok
6> code_lock:button(1).
ok
7> code_lock:button(1).
{error,wrong_code,1}
8> code_lock:button(1).
ok
9> code_lock:button(1).
ok
10> code_lock:button(1).
Suspended (10000 ms)
{error,suspended}
11> code_lock:button(2).
{error,suspended}
Locked
12> code_lock:button(2).
ok
13>

