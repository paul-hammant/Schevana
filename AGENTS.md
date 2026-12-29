# Rules for changes here

[README.md](README.md) explains the port, [CHECK.md](CHECK.md) its checks and
[TRANSLATOR.md](TRANSLATOR.md) how most of it is made.

- Run `tests/run.sh` and `tools/readme.py --check` before every push. Nothing
  is skipped to make them pass.
- A file that says it is generated isn't edited: the translator is, or
  `tools/aether/ports.ss`. A port follows Schevana's code at the commit that
  `tools/upstream.sh` names.
- A change in behavior comes with a check of it, as low in the pyramid as it
  can be: what computes is a module with no window, and has a unit spec or a
  scenario in the oracle; the desktop's specs are for what only a running
  program shows.
- Nothing of Schevana's own tree is committed here, and nothing of ours to the
  `upstream` branch.
- What the port is built with is fetched, at the commits that `tools/deps.sh`
  names, and never changed in `deps/`: a change to it is made upstream, and the
  commit moved.
- What Aether or aether-ui made hard goes into [GAPS.md](GAPS.md), once it has
  been reproduced by itself, and comes out when it is fixed.
- Every app has a page of the same shape, and pictures that `tools/shots.py`
  makes. No picture shows anything of the person's who took it.
- American spelling. A comment says why, briefly, in plain English, and what is
  true now. Lines of Scheme are at most 80 characters.
