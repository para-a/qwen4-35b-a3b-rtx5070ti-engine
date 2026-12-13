pass

Stage 03 verified independently (2026-12-11):
- Stage 01 (`check.md=pass`, commit `b40f791`) and Stage 02 (`check.md=pass`, `13` verified weight files / `85.388 GiB` NOCOW `C` + `3` shard-2 symlinks) verified cleanly.
- Track B (`engines/llama.cpp` clean @ `4b57c87f35` atop `42db93ea2b`, `14/14` exported patches in `patches/llama.cpp/`): `test-backend-ops` (`MUL_MAT`, `MUL_MAT_ID`, `FLASH_ATTN_EXT`, `DSV4_HC_PRE`) `0` failures, `cuobjdump` `0` register spills on custom Blackwell kernels, `temp=0` equivalence & `MTP`/`DFlash2` + `1-bit Head Proxy` smoke passed within VRAM/RAM/swap caps.
- Track C (`engines/basalt` clean @ `07664a9a18`, `patches/basalt/UPSTREAM_BASE.txt`): CUDA `13.0.88` build verified, `launch_basalt.sh --ple-io ram` rejected (`rc=2`), `SC117` NVFP4 `--ple-io direct` smoke passed `mem_probe.sh` (`gpu_apps=12,678/14,336 MiB`, `anon_rss=11,513/25,088 MiB`, `cgroup_swap=0/64 MiB`), `stop_server.sh` left `0` inference GPU processes, `powerprofilesctl get == balanced`, and `/home/para/llm-engine` untouched.
