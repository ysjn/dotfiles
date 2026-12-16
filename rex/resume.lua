-- Temporary Program Resume (OSC 7577) trust rule for Antigravity CLI (agy).
-- Paired with ~/.gemini/config/hooks/osc7577-resume.ts until agy supports
-- OSC 7577 natively (google-antigravity/antigravity-cli#1939) and Rex ships a
-- built-in rule.
rex.set("resume.trust.agy", {
  command = { { "agy", "antigravity" }, "--conversation", rex.match.uuid },
})

-- Match interactive agy sessions launched through the local GenAI Gateway wrapper
-- (~/.local/bin/agy-gateway -> node .../gemini-double-check/scripts/gateway.ts).
rex.set("resume.trust.agy-gateway", {
  command = {
    "node",
    os.getenv("HOME") .. "/.codex/skills/gemini-double-check/scripts/gateway.ts",
    "--conversation",
    rex.match.uuid,
  },
})
