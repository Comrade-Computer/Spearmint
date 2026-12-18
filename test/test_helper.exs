# Copyright (C) 2026 Aaron Schmidlkofer

# 1. Start the tracer and direct output to the console
# :dbg.tracer()

# 2. Trace all processes (:all) or a specific one
# :dbg.p(:all, :c)

# 3. Specify the :ets write functions you want to watch
# :ets.insert/2
# :dbg.tp(:ets, :insert, 2, [])
# :ets.insert_new/2
# :dbg.tp(:ets, :insert_new, 2, [])

ExUnit.start()
