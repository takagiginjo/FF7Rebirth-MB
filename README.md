# v1.6 runtime pixel capture
Preserves v1.5 camera velocity and settings. Final pixel shader replacement intentionally disabled.
Dumps pixel bytecode with flattened velocity name or either identified runtime CRC to files next to add-on log, named *-ShaderInventory-ps_XXXXXXXX.cso. Logs first pixel pipeline bind per candidate PSO. A bind is not proof of a draw.
Build using existing workflow. Send main log and dumped CSO files. Keep native game motion blur on.
No Windows compile or runtime validation performed.
