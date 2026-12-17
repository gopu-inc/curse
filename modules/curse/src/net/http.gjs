// HTTP for Curse apps: the same runtime layer as the httplib package (gs_http_* built-ins,
// which run curl), with an ok/error state, one auth header and URL encoding.
//
// Calls block until the response arrives (60 s at most): call curse::redraw_now() after
// setting a "Loading…" label so the screen shows it first. The runtime returns an empty
// string on any failure and does not expose the status code, so ok() means "got a body".

import .json as json

muts http_ok = false
muts http_error = ""
muts auth_value = ""
muts last_url = ""

pub fn ok(): bool { ret http_ok }
pub fn error(): string { ret http_error }
pub fn url(): string { ret last_url }

// Authorization header value for the following requests, e.g. "Bearer ghp_..." or
// "Basic ...". An empty string removes it.
pub fn set_authorization(p_value: string) { auth_value = p_value }
pub fn set_bearer(p_token: string) {
    if (p_token == "") { auth_value = "" } else { auth_value = "Bearer " + p_token }
}

fn header_line(): string {
    if (auth_value == "") { ret "Accept: application/json" }
    ret "Authorization: " + auth_value
}

fn finish(p_url: string, p_body: string): string {
    last_url = p_url
    if (p_body == "") {
        http_ok = false
        http_error = "no response (network error, HTTP error status, or timeout): " + p_url
    } else {
        http_ok = true
        http_error = ""
    }
    ret p_body
}

pub fn get(p_url: string): string {
    ret finish(p_url, gs_http_get_headers(p_url, header_line()))
}

pub fn get_timeout(p_url: string, p_seconds: int): string {
    ret finish(p_url, gs_http_get_timeout(p_url, p_seconds))
}

// POST with a raw body (curl --data-binary; no content type is set).
pub fn post(p_url: string, p_body: string): string {
    ret finish(p_url, gs_http_request("POST", p_url, p_body))
}

// POST a JSON document, with the Bearer token if one is set.
pub fn post_json(p_url: string, p_json: string): string {
    muts bearer = ""
    if (auth_value != "") { bearer = auth_value }
    ret finish(p_url, gs_http_post_json(p_url, p_json, bearer))
}

pub fn put(p_url: string, p_body: string): string { ret finish(p_url, gs_http_request("PUT", p_url, p_body)) }
pub fn patch(p_url: string, p_body: string): string { ret finish(p_url, gs_http_request("PATCH", p_url, p_body)) }
pub fn delete(p_url: string): string { ret finish(p_url, gs_http_request("DELETE", p_url, "")) }

// GET and load the JSON answer for json::get / json::values. False on network or JSON errors.
pub fn get_json(p_url: string): bool {
    lt body = get(p_url)
    if (body == "") { ret false }
    if (!json::parse(body)) {
        http_ok = false
        http_error = "invalid JSON from " + p_url + ": " + json::last_error()
        ret false
    }
    ret true
}

pub fn post_json_json(p_url: string, p_json: string): bool {
    lt body = post_json(p_url, p_json)
    if (body == "") { ret false }
    if (!json::parse(body)) {
        http_ok = false
        http_error = "invalid JSON from " + p_url + ": " + json::last_error()
        ret false
    }
    ret true
}

// ---- URL encoding ------------------------------------------------------------------

lt HEXU = "0123456789ABCDEF"
lt B64T = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
lt SAFE = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"

fn b64_index(p_char: string): int {
    muts k = 0
    while (k < 64) {
        if (B64T[k] == p_char) { ret k }
        k = k + 1
    }
    ret 0
}

// Byte value of a one-byte string, through base64 (Goscript has no ord()).
fn byte_value(p_byte: string): int {
    lt encoded = gs_base64_encode(p_byte)
    ret b64_index(encoded[0]) * 4 + b64_index(encoded[1]) / 16
}

// Percent-encodes text for a query string or path segment (UTF-8 aware).
pub fn encode(p_text: string): string {
    muts out = ""
    lt total = p_text.len()
    muts k = 0
    while (k < total) {
        lt c = p_text[k]
        if (gs_string_contains(SAFE, c) == 1) { out = out + c }
        else {
            lt value = byte_value(c)
            out = out + "%" + HEXU[value / 16] + HEXU[value % 16]
        }
        k = k + 1
    }
    ret out
}
