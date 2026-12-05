use std::io::{BufRead, BufReader, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::thread;
use tauri::Manager;

// Helper to percent-decode URL paths
fn percent_decode(s: &str) -> String {
    let mut decoded = Vec::new();
    let bytes = s.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            let h = char::from(bytes[i + 1]).to_digit(16);
            let l = char::from(bytes[i + 2]).to_digit(16);
            if let (Some(h_val), Some(l_val)) = (h, l) {
                decoded.push((h_val * 16 + l_val) as u8);
                i += 3;
                continue;
            }
        }
        decoded.push(bytes[i]);
        i += 1;
    }
    String::from_utf8_lossy(&decoded).into_owned()
}

// Get MIME type for file extensions
fn get_mime_type(path: &Path) -> &'static str {
    match path.extension().and_then(|ext| ext.to_str()) {
        Some("html") | Some("htm") => "text/html; charset=utf-8",
        Some("css") => "text/css; charset=utf-8",
        Some("js") | Some("mjs") => "application/javascript; charset=utf-8",
        Some("json") => "application/json; charset=utf-8",
        Some("png") => "image/png",
        Some("jpg") | Some("jpeg") => "image/jpeg",
        Some("gif") => "image/gif",
        Some("webp") => "image/webp",
        Some("avif") => "image/avif",
        Some("svg") => "image/svg+xml; charset=utf-8",
        Some("ico") => "image/x-icon",
        Some("woff") => "font/woff",
        Some("woff2") => "font/woff2",
        Some("ttf") => "font/ttf",
        Some("otf") => "font/otf",
        Some("wasm") => "application/wasm",
        Some("mp4") => "video/mp4",
        Some("webm") => "video/webm",
        Some("bin") => "application/octet-stream",
        Some("cube") => "text/plain; charset=utf-8",
        Some("glsl") | Some("vert") | Some("frag") => "text/plain; charset=utf-8",
        Some("xml") => "application/xml; charset=utf-8",
        Some("txt") => "text/plain; charset=utf-8",
        Some("map") => "application/json; charset=utf-8",
        _ => "application/octet-stream",
    }
}

// Resolve persistent autosave session file path in LocalAppData
fn autosave_file_path(public_dir: &Path) -> PathBuf {
    if let Ok(local_app_data) = std::env::var("LOCALAPPDATA") {
        let dir = PathBuf::from(local_app_data).join("com.effect.desktop");
        let _ = std::fs::create_dir_all(&dir);
        return dir.join("autosave-session.json");
    }
    public_dir.join("autosave-session.json")
}

// Read full HTTP request headers and optional Content-Length body from stream
fn read_request(stream: &mut TcpStream) -> Option<(String, Vec<u8>)> {
    let mut reader = BufReader::new(stream.try_clone().ok()?);
    let mut headers = String::new();
    let mut content_length: usize = 0;
    loop {
        let mut line = String::new();
        match reader.read_line(&mut line) {
            Ok(0) => return None,
            Ok(_) => {
                if let Some((k, v)) = line.split_once(':') {
                    if k.trim().eq_ignore_ascii_case("content-length") {
                        if let Ok(len) = v.trim().parse::<usize>() {
                            content_length = len;
                        }
                    }
                }
                headers.push_str(&line);
                if line == "\r\n" || line == "\n" {
                    break;
                }
            }
            Err(_) => return None,
        }
    }
    let mut body = Vec::new();
    if content_length > 0 && content_length <= 5 * 1024 * 1024 {
        body.resize(content_length, 0);
        if reader.read_exact(&mut body).is_err() {
            return None;
        }
    }
    Some((headers, body))
}

// Handle client TCP stream
fn handle_client(mut stream: TcpStream, public_dir: PathBuf) {
    let (headers, req_body) = match read_request(&mut stream) {
        Some(r) => r,
        None => return,
    };

    let first_line = match headers.lines().next() {
        Some(line) => line.to_string(),
        None => return,
    };

    // Parse request line: GET /path HTTP/1.1
    let parts: Vec<&str> = first_line.split_whitespace().collect();
    if parts.len() < 2 {
        return;
    }
    let method = parts[0];
    let full_path = parts[1];

    // Handle CORS preflight
    if method == "OPTIONS" {
        let response = "HTTP/1.1 204 No Content\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS, PATCH, DELETE\r\nAccess-Control-Allow-Headers: *\r\n\r\n";
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    // Handle API requests locally
    if full_path.contains("/api/") {
        if full_path.contains("/api/autosave") {
            let save_path = autosave_file_path(&public_dir);
            if method == "POST" {
                if serde_json::from_slice::<serde_json::Value>(&req_body).is_ok() {
                    let tmp_path = save_path.with_extension("json.tmp");
                    if std::fs::write(&tmp_path, &req_body).is_ok() {
                        let _ = std::fs::rename(&tmp_path, &save_path);
                    } else {
                        let _ = std::fs::write(&save_path, &req_body);
                    }
                    let resp_body = r#"{"ok":true}"#;
                    let response = format!(
                        "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nCache-Control: no-store\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS, PATCH, DELETE\r\nAccess-Control-Allow-Headers: *\r\n\r\n{}",
                        resp_body.len(),
                        resp_body
                    );
                    let _ = stream.write_all(response.as_bytes());
                } else {
                    let resp_body = r#"{"error":"invalid json"}"#;
                    let response = format!(
                        "HTTP/1.1 400 Bad Request\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nAccess-Control-Allow-Origin: *\r\n\r\n{}",
                        resp_body.len(),
                        resp_body
                    );
                    let _ = stream.write_all(response.as_bytes());
                }
                return;
            }
            let body = std::fs::read_to_string(&save_path).unwrap_or_else(|_| "{}".to_string());
            let response = format!(
                "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nCache-Control: no-store\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS, PATCH, DELETE\r\nAccess-Control-Allow-Headers: *\r\n\r\n{}",
                body.len(),
                body
            );
            let _ = stream.write_all(response.as_bytes());
            return;
        }
        let body = if full_path.contains("/api/presets/public") {
            let presets_path = public_dir.join("api-presets-public.json");
            std::fs::read_to_string(presets_path).unwrap_or_else(|_| "[]".to_string())
        } else if full_path.contains("/api/presets/shared/") {
            let share_id = full_path
                .split("/api/presets/shared/")
                .nth(1)
                .unwrap_or("")
                .split('?')
                .next()
                .unwrap_or("");
            let presets_path = public_dir.join("api-presets-public.json");
            if let Ok(presets_content) = std::fs::read_to_string(presets_path) {
                if let Ok(serde_json::Value::Array(presets_array)) =
                    serde_json::from_str(&presets_content)
                {
                    let mut found = "{}".to_string();
                    for preset in presets_array {
                        if let Some(p_share_id) =
                            preset.get("share_id").and_then(|id| id.as_str())
                        {
                            if p_share_id == share_id {
                                found = preset.to_string();
                                break;
                            }
                        }
                    }
                    found
                } else {
                    "{}".to_string()
                }
            } else {
                "{}".to_string()
            }
        } else if full_path.contains("/api/presets/tags") {
            let tags_path = public_dir.join("api-presets-tags.json");
            std::fs::read_to_string(tags_path).unwrap_or_else(|_| "[]".to_string())
        } else if full_path.contains("/api/users/me") {
            // Return a mock ultra user
            r#"{"id":"local","email":"user@local","name":"Local User","plan":"ultra","features":["pro","animate","ultra"]}"#.to_string()
        } else if full_path.contains("/api/events") {
            "{}".to_string()
        } else if method == "POST" {
            "{}".to_string()
        } else {
            "[]".to_string()
        };
        let response = format!(
            "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS, PATCH, DELETE\r\nAccess-Control-Allow-Headers: *\r\n\r\n{}",
            body.len(),
            body
        );
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    if method != "GET" {
        let response = "HTTP/1.1 405 Method Not Allowed\r\nContent-Length: 0\r\n\r\n";
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    // Split path and query
    let (path_part, query_part) = match full_path.find('?') {
        Some(idx) => (&full_path[..idx], &full_path[idx + 1..]),
        None => (full_path, ""),
    };

    // Check for Next.js RSC requests — return 404 so the app falls back to full page load
    if query_part.contains("_rsc") {
        let response = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n";
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    // Percent-decode path
    let decoded_path = percent_decode(path_part);

    // Resolve file path
    let relative_path = if decoded_path.starts_with('/') {
        &decoded_path[1..]
    } else {
        &decoded_path
    };

    let mut file_path = public_dir.join(relative_path);

    // If it's a directory, append index.html
    if file_path.is_dir() {
        file_path = file_path.join("index.html");
    } else if !file_path.exists() && file_path.extension().is_none() {
        // Try file.html first
        let with_ext = file_path.with_extension("html");
        if with_ext.exists() {
            file_path = with_ext;
        } else {
            // Try directory/index.html
            let dir_index = public_dir.join(relative_path).join("index.html");
            if dir_index.exists() {
                file_path = dir_index;
            } else {
                // SPA fallback: serve root index.html for client-side routing
                file_path = public_dir.join("index.html");
            }
        }
    }

    // Final fallback: if the file doesn't exist and it's not a static asset, serve index.html (SPA)
    if !file_path.exists() || !file_path.is_file() {
        // Only SPA-fallback for non-asset paths (assets have extensions like .js, .css, etc.)
        if path_part.contains('.') {
            // It's an asset request that's truly missing
            let response = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n";
            let _ = stream.write_all(response.as_bytes());
            return;
        }
        // Client-side route fallback
        file_path = public_dir.join("index.html");
        if !file_path.exists() {
            let response = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n";
            let _ = stream.write_all(response.as_bytes());
            return;
        }
    }

    // Read file contents
    let content = match std::fs::read(&file_path) {
        Ok(c) => c,
        Err(_) => {
            let response = "HTTP/1.1 500 Internal Server Error\r\nContent-Length: 0\r\n\r\n";
            let _ = stream.write_all(response.as_bytes());
            return;
        }
    };

    // Get mime type
    let mime_type = get_mime_type(&file_path);

    // Determine cache policy based on file type
    let cache_control = if decoded_path.contains("/assets/") {
        // Hashed assets (like *-B5Qt9EMX.js) — cache for 1 year
        // They contain content hashes in their filenames
        "Cache-Control: public, max-age=31536000, immutable\r\n"
    } else if mime_type.starts_with("image/") || mime_type.starts_with("font/") {
        // Images and fonts — cache for 1 day
        "Cache-Control: public, max-age=86400\r\n"
    } else if decoded_path.ends_with(".json") {
        // JSON files (effects.json, all-shaders.json) — no cache
        "Cache-Control: no-cache\r\n"
    } else {
        // Everything else — short cache
        "Cache-Control: public, max-age=3600\r\n"
    };

    let response_header = format!(
        "HTTP/1.1 200 OK\r\n\
         Content-Type: {}\r\n\
         Content-Length: {}\r\n\
         {}\
         Access-Control-Allow-Origin: *\r\n\
         X-Content-Type-Options: nosniff\r\n\r\n",
        mime_type,
        content.len(),
        cache_control
    );

    if stream.write_all(response_header.as_bytes()).is_ok() {
        let _ = stream.write_all(&content);
    }
}

// Start static file server on a fixed port (falling back to OS-assigned if busy)
fn start_server(public_dir: PathBuf) -> u16 {
    let listener = TcpListener::bind("127.0.0.1:47891")
        .or_else(|_| TcpListener::bind("127.0.0.1:0"))
        .expect("Failed to bind to local port");
    let port = listener
        .local_addr()
        .expect("Failed to get local address")
        .port();

    thread::spawn(move || {
        for stream in listener.incoming() {
            if let Ok(s) = stream {
                let dir_clone = public_dir.clone();
                thread::spawn(move || {
                    handle_client(s, dir_clone);
                });
            }
        }
    });

    port
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    // 1. Resolve the public directory path early, before Tauri starts
    let public_dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../public");
    if !public_dir.exists() {
        // In release/bundled mode, look for the resource directory
        eprintln!("WARNING: dev public dir not found at {:?}", public_dir);
    }
    let public_dir = std::fs::canonicalize(&public_dir).unwrap_or(public_dir);

    // 2. Start the local HTTP server BEFORE Tauri launches
    println!("EFFECT_PUBLIC_DIR: {:?}", public_dir);
    let port = start_server(public_dir.clone());
    println!("EFFECT_SERVER_PORT: {}", port);

    // 3. Write the port to an env var so the window config can reference it
    let url_str = format!("http://127.0.0.1:{}", port);
    println!("EFFECT_URL: {}", url_str);

    tauri::Builder::default()
        .setup(move |app| {
            // Navigate the main window to our local HTTP server
            if let Some(window) = app.get_webview_window("main") {
                if let Ok(url) = url_str.parse::<tauri::Url>() {
                    println!("Navigating to: {}", url);
                    let _ = window.navigate(url);
                } else {
                    eprintln!("Failed to parse URL: {}", url_str);
                }
            } else {
                eprintln!("Could not find main window");
            }

            if cfg!(debug_assertions) {
                app.handle().plugin(
                    tauri_plugin_log::Builder::default()
                        .level(log::LevelFilter::Info)
                        .build(),
                )?;
            }
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
