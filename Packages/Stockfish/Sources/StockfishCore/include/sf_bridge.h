// C interface to the in-process Stockfish engine. One engine per process.
#ifndef SF_BRIDGE_H
#define SF_BRIDGE_H

#ifdef __cplusplus
extern "C" {
#endif

/// Called once per complete UCI output line, in order, from an engine thread.
typedef void (*sf_line_callback)(const char *line, void *ctx);

/// Starts Stockfish on its own thread. Safe to call more than once (later calls are ignored).
void sf_start(sf_line_callback cb, void *ctx);

/// Sends one UCI command (no newline needed).
void sf_send(const char *cmd);

#ifdef __cplusplus
}
#endif

#endif
