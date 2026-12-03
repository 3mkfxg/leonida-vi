longroad

longroad is free software: you can redistribute it and/or modify it under the terms of the GNU General
Public License as published by the Free Software Foundation, either version 3 of the License, or (at your
option) any later version. See LICENSE.

This is a modified version of GPL-3.0-or-later software. It was started on 1 December 2026 from a copy of
that code, renamed and changed since; changes made here are Copyright (C) 2026 Lesloo. Most of the code was
written by others and remains theirs:

- VIctory, by Marvisak and its contributors: the original layer (loader, system functions, graphics
  translation).
- foxhound, by readmet3xt-lab and its contributors.
- VIctory-NVIDIA, by trustno1-coder and its contributors, with the pull requests of t90, Starchaser1024,
  yeedgrthfgv, 101Leafy, Manley.B and others.
- VIctory-Nvidia-Linux, by dakisback2: the shader translator and the hardware ray tracing.
- Darner, by trustno1-coder (TrustNo1/Darner 60c766d0): the texture park (`LONGROAD_TEX_PARK`, pool.rs and
  resource/park.rs) and page buffers for windows (`LONGROAD_PAGE_WINDOWS`, pagewin.rs); and (Darner
  e6245bf5) the wave64 fold, two console lanes to a host lane (`LONGROAD_WAVE_FOLDED`, longroad-shader
  fold.rs and oracle64.rs, docs\wave64-folded.md).
- Pieces from Biskwit (VIctory-reloaded), KyleS98 (VIctory-Neo), tiadiff (VIctory-NVIDIA-LowStutter),
  Ranxanat0r, DexNom, Belobug, fxceless, skornuta, ubiquitarianism (mandy), tshadofr (Leila), eikkapine
  (VIctory AMD) and the other authors named in the source comments next to their work.

Code from outside these projects keeps its own notices: AMD (crates/longroad-formats/src/texture.rs),
Valve (crates/longroad-shader/src/gfx10/opcodes.rs) and XCL (crates/longroad-loader/src/console_insn.rs).

NVIDIA's and AMD's SDK files are not part of this repository; the scripts in scripts\ download them from
their makers, under their own licences. No game files are part of this repository either.
