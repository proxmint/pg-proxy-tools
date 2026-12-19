#include "postgres.h"

#include "fmgr.h"
#include "funcapi.h"
#include "mb/pg_wchar.h"
#include "utils/builtins.h"

#include "proxy_line.h"

PG_MODULE_MAGIC;

PG_FUNCTION_INFO_V1(parse_proxy);
PG_FUNCTION_INFO_V1(proxy_url);

/* The argument as UTF-8, which is what percent-encoding in a URL means. */
static slice
read_text(text *value)
{
	char	   *raw = VARDATA_ANY(value);
	int			len = VARSIZE_ANY_EXHDR(value);
	char	   *utf8 = pg_server_to_any(raw, len, PG_UTF8);
	slice		s;

	s.ptr = utf8;
	s.len = utf8 == raw ? (size_t) len : strlen(utf8);
	return s;
}

/* UTF-8 back to the encoding of the database. */
static Datum
write_text(slice s)
{
	char	   *server = pg_any_to_server(s.ptr, (int) s.len, PG_UTF8);

	return PointerGetDatum(cstring_to_text_with_len(server, server == s.ptr ? (int) s.len : (int) strlen(server)));
}

/* parse_proxy(line) -> (scheme, host, port, username, password), NULL when it isn't a proxy */
Datum
parse_proxy(PG_FUNCTION_ARGS)
{
	slice		line = read_text(PG_GETARG_TEXT_PP(0));
	slice		part[5];
	proxy_line	p;
	TupleDesc	desc;
	Datum		values[5];
	bool		nulls[5] = {false};

	if (!proxy_line_parse(line.ptr, line.len, &p))
		PG_RETURN_NULL();
	if (get_call_result_type(fcinfo, NULL, &desc) != TYPEFUNC_COMPOSITE || desc->natts != 5)
		elog(ERROR, "parse_proxy must return five columns");

	part[0] = p.scheme;
	part[1] = p.host;
	part[3] = p.user;
	part[4] = p.pass;
	for (int i = 0; i < 5; i++)
	{
		if (i == 2)
			values[i] = Int32GetDatum(p.port);
		else if (part[i].ptr == NULL)
			nulls[i] = true;
		else
		{
			if (i > 2 && p.encoded)
			{
				char	   *plain = palloc(part[i].len + 1);

				part[i].len = proxy_decode(part[i], plain);
				part[i].ptr = plain;
			}
			values[i] = write_text(part[i]);
		}
	}
	PG_RETURN_DATUM(HeapTupleGetDatum(heap_form_tuple(BlessTupleDesc(desc), values, nulls)));
}

/* proxy_url(line [, default_scheme]) -> text, NULL when the line isn't a proxy */
Datum
proxy_url(PG_FUNCTION_ARGS)
{
	slice		line = read_text(PG_GETARG_TEXT_PP(0));
	slice		scheme = proxy_scheme(read_text(PG_GETARG_TEXT_PP(1)));
	proxy_line	p;
	char	   *url;

	if (scheme.ptr == NULL)
		ereport(ERROR,
				(errcode(ERRCODE_INVALID_PARAMETER_VALUE),
				 errmsg("the default scheme must be http, https, socks4, socks4a, socks5 or socks5h")));
	if (!proxy_line_parse(line.ptr, line.len, &p))
		PG_RETURN_NULL();
	url = palloc(PROXY_URL_MAX(line.len));
	/* Plain ASCII: hosts are, and the login is percent-encoded. */
	PG_RETURN_TEXT_P(cstring_to_text_with_len(url, (int) proxy_line_url(&p, scheme, url)));
}
