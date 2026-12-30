# Environments

The tree of the REPLs' environments: what each one is, the names it was given and its own. A child is forked here, shared more names, given a REPL, loaded a file of Scheme or dropped. A thread's says how many jobs it has, and can be told to stop them. In `/worklets` live the procedures that `define-worklet` makes, which any thread of a pool runs: `(vat-send! (vat-pool) f '(1 2) show)`; how many threads it has is set here.

The original is [schevana/apps/envs.sls](https://github.com/paul-hammant/Schevana/blob/upstream/schevana/apps/envs.sls), on the `upstream` branch ([guide](https://github.com/paul-hammant/Schevana/blob/upstream/docs/ENVIRONMENTS.md)).

![A sandbox that has Scheme and one name of the world's, `clock`](environments.png)

*A sandbox that has Scheme and one name of the world's, `clock`*

| | |
|---|---|
| Original | `schevana/apps/envs.sls` |
| Port | [`app_environments.ae`](app_environments.ae), by hand; the environments are [`schaeme`](../lib/schaeme/module.ae)'s |
| Stands on | `schaeme`, `sch_vat`, `sch_worklets`, `sch_world`, `sch_table`, `sch_menu`, `sch_dialog` |
| Checked by | unit `spec_env`, `spec_envs`, `spec_vat`, `spec_worklets`; desktop |

## In Scheme, and in Aether

A sandbox in Schevana is a Chez environment on a pure base. Here it is a node that looks a name up in itself, then among what it was shared, then in Scheme alone, and never above.

Schevana's:

**`schevana/services/env.sls`**

```scheme
   (env-register-kind! 'sandbox
     'title "Sandbox"
     'base 'core
     'forks '(sandbox thread)
     'doc "Scheme's pure core, and only what is shared with it")))
```

The port's:

**`lib/schaeme/module.ae`**

```aether
lookup(me: *Turn, e: *Env, name: string) -> *Val {
    at = e
    while at != null {
        v = own_value(at, name)
        if v != null { return v }
        if at.sealed {
            target = shared_from(at, name)
            // (what one that is apart was given is among its own)
            if target != "" && !at.apart { return lookup(me, at.parent, target) }
            v = own_value(scheme_alone(me), name)
            return if v != null && is_held_back(v) && is_confined(e) { null as *Val } else { v }
        }
        at = at.parent
    }
    return null
}
...
nest(me: *Turn, parent: *Env, name: string, sealed: bool) -> *Env {
    e = new_env(me, name, parent)
    e.sealed = sealed
    e.confined = sealed
    e.inner = true
    return e
}
```

(`...` stands for lines left out.)

## Running it

```bash
./build.sh
```

```bash
build/schevana Environments
```

Building makes no checks, so this is the fast way too.

## How it is checked

`spec_env` tries to get out of a sandbox: by a name, from inside a procedure, through a fork of its own, by setting what it was given; and `spec_envs`, by `eval` and by a macro that is handed a name. The desktop spec forks, shares and drops. `spec_vat` holds a thread's jobs to their order, their answers and being killed, most of it with a double in place of the thread. `spec_envs` says the forms of Schevana's guide to real threads: `env-fork`, `vat-eval!`, `vat-send!`, `proc-wait`. `spec_worklets` has a pool's threads do jobs side by side, and refuses a worklet that names anything of the world's. What is shared with a thread's is a copy, and a name is shared under itself.

## The picture

```bash
./build.sh --driver
```

```bash
tools/shots.py environments
```
