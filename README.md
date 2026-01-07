# xmlm_workshop

[![Package Version](https://img.shields.io/hexpm/v/xmlm_workshop)](https://hex.pm/packages/xmlm_workshop)
[![Hex Docs](https://img.shields.io/badge/hex-docs-ffaff3)](https://hexdocs.pm/xmlm_workshop/)

Workshopping new functions for [xmlm](https://github.com/mooreryan/gleam_xmlm), which is a pretty minimal library.

## Profiling

Here are two ways you may want to do it.

```erlang
fprof:trace(start),
fprof:apply(yo, xyz__test, []),
fprof:trace(stop),
fprof:profile(),
fprof:analyse("xyz_profile.fprof").
```

Or this:

```erlang
fprof:apply(yo, xyz__test, []).
fprof:profile().
fprof:analyse({dest, "xyz_profile.fprof"}).
```

## License

[![license MIT or Apache
2.0](https://img.shields.io/badge/license-MIT%20or%20Apache%202.0-blue)](https://github.com/mooreryan/gleam_qcheck)

Copyright (c) 2026 Ryan M. Moore

Licensed under the Apache License, Version 2.0 or the MIT license, at your option. This program may not be copied, modified, or distributed except according to those terms.
