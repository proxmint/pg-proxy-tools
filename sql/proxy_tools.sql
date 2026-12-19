-- complain if script is sourced in psql, rather than via CREATE EXTENSION
\echo Use "CREATE EXTENSION proxy_tools" to load this file. \quit

CREATE FUNCTION parse_proxy(
    line text,
    OUT scheme text, OUT host text, OUT port integer, OUT username text, OUT password text
)
AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

CREATE FUNCTION proxy_url(line text, default_scheme text DEFAULT 'http') RETURNS text
AS 'MODULE_PATHNAME' LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;

COMMENT ON FUNCTION parse_proxy(text) IS 'Splits a proxy line in any common format into its parts, NULL when it isn''t a proxy';
COMMENT ON FUNCTION proxy_url(text, text) IS 'Writes a proxy line in any common format as one URL, NULL when it isn''t a proxy';
