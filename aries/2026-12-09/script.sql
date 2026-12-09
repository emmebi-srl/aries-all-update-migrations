-- AI assistant of the web app (Web API POST api/assistant/chat): a chat that reads Aries data through the MCP
-- server of the Web API (/mcp, read-only tools on customers, invoices and installments).
-- Configuration "assistente_aries": chat completions with tool calling through the OpenClaw backend API bridge, agent
-- "assistente-aries" (infrastructure: playbooks/setup-assistant-agent.yml), like the other Aries agents. Inserted
-- disabled on every installation: to turn it on set `credenziali_json` ({"api_key":"<key of the aries-assistant
-- bridge client>"}) and `attivo` = b'1'. Any OpenAI-compatible endpoint works too (provider, endpoint, modello).
-- Each provider call opens its own OpenClaw session, deleted after the answer (elimina_sessione_dopo_esito).
-- `configurazione_json` may also hold "system_prompt" (replaces the default one), "max_steps" (tool rounds,
-- default 8), "request_options" (extra fields of the provider request) and "stream": false when the provider
-- cannot stream tool calls.
-- A rerun keeps the row as it is (key and attivo are set by hand).

INSERT INTO `agente_ai_configurazione` (
	`uuid`,
	`codice`,
	`descrizione`,
	`rif_applicazione`,
	`provider`,
	`tipo_configurazione`,
	`endpoint`,
	`modello`,
	`agente`,
	`configurazione_json`,
	`credenziali_json`,
	`email_notifiche_json`,
	`timeout_secondi`,
	`elimina_sessione_dopo_esito`,
	`attivo`,
	`data_ins`
)
SELECT
	UUID(),
	'assistente_aries',
	'Assistente AI della web app: risponde su clienti, fatture e scadenze tramite il server MCP di Aries',
	'web',
	'openclaw',
	'openai_chat_completions',
	'http://192.168.12.239:18890/v1/chat/completions',
	'openclaw/assistente-aries',
	'assistente-aries',
	'{"max_steps":8}',
	'{}',
	NULL,
	120,
	b'1',
	b'0',
	NOW()
FROM DUAL
WHERE NOT EXISTS (
	SELECT 1 FROM `agente_ai_configurazione` WHERE `codice` = 'assistente_aries'
);
