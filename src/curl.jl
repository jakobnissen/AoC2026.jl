"""
Minimal blocking HTTP GET on top of libcurl's easy interface.

This exists because Downloads.jl is not compatible with `juliac --trim`: it stores
callbacks as untyped `Function` fields, uses `@nospecialize` I/O streams and spawns
tasks with `errormonitor`. Here, all calls are concretely typed.
"""
module Curl

using LibCURL:
    LibCURL,
    CURL_ERROR_SIZE,
    CURLE_OK,
    CURLINFO_RESPONSE_CODE,
    CURLOPT_ACCEPT_ENCODING,
    CURLOPT_CAINFO,
    CURLOPT_CAPATH,
    CURLOPT_CONNECTTIMEOUT,
    CURLOPT_ERRORBUFFER,
    CURLOPT_HTTPHEADER,
    CURLOPT_NOSIGNAL,
    CURLOPT_TIMEOUT,
    CURLOPT_URL,
    CURLOPT_WRITEDATA,
    CURLOPT_WRITEFUNCTION

using NetworkOptions: ca_roots_path

"Server responded. `status` is the HTTP status code, which may indicate failure."
struct Response
    status::Int
    body::Vector{UInt8}
end

"The request failed before a response was received, e.g. network or TLS error."
struct RequestError
    message::String
end

# libcurl write callback. `userdata` points to the `Vector{UInt8}` to append to.
function write_callback(data::Ptr{UInt8}, size::Csize_t, nmemb::Csize_t, userdata::Ptr{Cvoid})::Csize_t
    buffer = unsafe_pointer_to_objref(userdata)::Vector{UInt8}
    n = (size * nmemb) % Int
    old_length = length(buffer)
    resize!(buffer, old_length + n)
    GC.@preserve buffer unsafe_copyto!(pointer(buffer, old_length + 1), data, n)
    return (n % Csize_t)::Csize_t
end

"""
    get(url::String, headers::Vector{Pair{String, String}})::Union{Response, RequestError}

Perform a blocking HTTP GET request to `url`, sending the given headers.
Return a `Response` if the server answered (regardless of status code),
or a `RequestError` if no response was obtained.
"""
function get(url::String, headers::Vector{Pair{String, String}})::Union{Response, RequestError}
    handle = LibCURL.curl_easy_init()
    handle == C_NULL && return RequestError("Could not initialize libcurl")
    header_list = Ptr{Cvoid}(C_NULL)
    try
        for (key, value) in headers
            new_list = LibCURL.curl_slist_append(header_list, key * ": " * value)
            new_list == C_NULL && return RequestError("Could not allocate HTTP header list")
            header_list = new_list
        end
        return perform_get(handle, url, header_list)
    finally
        LibCURL.curl_slist_free_all(header_list)
        LibCURL.curl_easy_cleanup(handle)
    end
end

function perform_get(handle::Ptr{Cvoid}, url::String, header_list::Ptr{Cvoid})::Union{Response, RequestError}
    body = UInt8[]
    errbuf = zeros(UInt8, CURL_ERROR_SIZE)
    write_cb = @cfunction(write_callback, Csize_t, (Ptr{UInt8}, Csize_t, Csize_t, Ptr{Cvoid}))
    ca_path = ca_roots_path()
    GC.@preserve body errbuf url ca_path begin
        setopt(handle, CURLOPT_URL, url)
        setopt(handle, CURLOPT_HTTPHEADER, header_list)
        setopt(handle, CURLOPT_WRITEFUNCTION, write_cb)
        setopt(handle, CURLOPT_WRITEDATA, pointer_from_objref(body))
        setopt(handle, CURLOPT_ERRORBUFFER, pointer(errbuf))
        setopt(handle, isdir(ca_path) ? CURLOPT_CAPATH : CURLOPT_CAINFO, ca_path)
        # Don't use signals for timeouts: unsafe in multithreaded programs
        setopt(handle, CURLOPT_NOSIGNAL, 1)
        setopt(handle, CURLOPT_CONNECTTIMEOUT, 30)
        setopt(handle, CURLOPT_TIMEOUT, 120)
        # Empty string: accept all encodings libcurl supports
        setopt(handle, CURLOPT_ACCEPT_ENCODING, "")
        code = LibCURL.curl_easy_perform(handle)
        if code != CURLE_OK
            return RequestError(error_message(code, errbuf))
        end
        status = Clong[0]
        LibCURL.curl_easy_getinfo(handle, CURLINFO_RESPONSE_CODE, status)
    end
    return Response(Int(only(status)), body)
end

function setopt(handle::Ptr{Cvoid}, option::UInt32, value::Union{Integer, Ptr, String})
    code = LibCURL.curl_easy_setopt(handle, option, value)
    # Setting options only fails on programmer error or out of memory
    code == CURLE_OK || error("curl_easy_setopt failed with code " * string(code))
    return nothing
end

function error_message(code::UInt32, errbuf::Vector{UInt8})::String
    len = something(findfirst(iszero, errbuf), length(errbuf) + 1) - 1
    iszero(len) || return String(errbuf[1:len])
    # The error buffer is not always filled; fall back to the generic message
    return unsafe_string(LibCURL.curl_easy_strerror(code))
end

end # module Curl
