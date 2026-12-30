# Codex Monitor for macOS

Source beta with a Spanish UI. This independent desktop utility measures local Codex storage, estimates process RSS and tracks system swap over time. Its dashboard keeps persistent browser data separate from caches.

To build locally, install Apple command line tools, Homebrew packages zstd and libsodium, and Python 3 for integration tests. Run `./comprobar.sh`, `./build.sh` and `python3 Tests/smoke.py`. Open the application in dist. The output is ad hoc signed for the build machine's architecture and macOS major release.

- **Optimizar ahora** estimates savings from old diagnostic logs in memory. With Codex and ChatGPT closed, confirm compression of up to 100 logs. Each replacement must reduce allocated blocks and pass verification. **Historial y deshacer** can restore matching copies from the last 20 batches. Caches, browser profiles and conversations are excluded. [Optimization guide in Spanish](Optimizar.md).
- **Resumen** sets a reference point. **Evolución** compares measurements. **Diagnóstico** explains changes using local rules.
- **Cambios** compares two local inventories. It separates changes in disk usage, Codex storage, system swap and process memory. Choose manual sampling or intervals of 5, 15, 30 or 60 minutes in the sidebar.
- **Proyectos** groups sessions by working directory. Reading a selected JSONL or Zstandard file shows a bounded preview in memory.
- **Sesiones** filters local sessions by modification age, project, format and archive status. Names start hidden. Pins exclude sessions or projects from batches. An optional streaming simulation counts compressed bytes without writing them. Encrypted batches save one independently verified archive per selected file. Originals stay in place, so no space is released. [Detailed guide in Spanish](Sesiones.md).
- **Copias** opens encrypted single-session backups. Extraction writes a new plaintext file outside the application data folders. It cannot recreate authenticated web sessions or reinsert a chat into the index.
- **Mi plan** simulates a review. It never clears caches. **Mantenimiento** can compress and restore eligible old diagnostic logs individually after confirmation when Codex and ChatGPT are closed. It retains one verified representation and removes the previous representation. Logs are private local files without extra encryption.
- The optional CLI and MCP interface return aggregate reports. In **Asistente**, connect the local MCP server and bundled Skill to Codex, test the connection, control permissions, copy a prompt or disconnect. Four read-only tools are initially available. Two optional tools let an agent submit a proposal and check its historical result. Only the app can approve and run an operation. No separate API key, automatic cleanup or telemetry. [Assistant guide in Spanish](Asistente.md).

**Navegador** shows the summed resident memory of recognized Codex renderer processes. **Ver procesos** opens a filtered list. **Ver evolución** displays this subset over time. Shared memory may be counted repeatedly. Process counts cannot identify tabs, websites or the memory that closing a page would release.

**Medir tarea** compares two full inventories and optionally samples memory, swap and free space every minute for the first hour. Automatic inventories can pause for that hour. Save up to ten local summaries to compare runs. Check **Diagnóstico** for the monitor’s own measurement cost.

**Sitios web** attributes a subset of on-disk IndexedDB storage using recognized directory names. Names are hidden initially. Site information stays in memory and is omitted from reports and summaries. This feature cannot assign RAM to a specific website or identify open tabs.

In **Navegador → Ver procesos**, select **Medir solo procesos** to refresh the process list without scanning storage. **Mayor aumento** sorts by RSS change since the last process reading. New and missing processes are accounted for separately. Per-process history is limited to 64 readings per active renderer, kept in memory and excluded from reports.

Expand the trend in **Navegador** to inspect four recent readings. **Aumento sostenido** flags repeated growth in renderer RSS. It is a local heuristic, independent of the pinned baseline. Check process counts and system memory pressure before drawing conclusions. The monitor takes no automatic action.

[Build from source](../README.md#compilar-y-probar) · [Security](../SECURITY.md) · [Contributing](../CONTRIBUTING.md). Use fictional examples in public issues. Report vulnerabilities through the repository’s private security channel.

Code and documentation are available under the [MIT License](../LICENSE). Zstandard and libsodium retain their own licenses.
