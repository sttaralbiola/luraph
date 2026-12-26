// src/bot/src/health.rs
//
// Tiny HTTP server with one job: answer GET /health with "200 OK".
// Render's Web Service needs something listening on $PORT, and
// UptimeRobot pings that same URL so the free instance doesn't sleep.
//
// Uses raw tokio TCP instead of a framework (axum/warp) so it won't
// pull in extra deps or fight with whatever Discord library
// (serenity/twilight/etc.) already owns your tokio runtime.

use std::env;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpListener;

pub async fn spawn_health_server() {
    let port = env::var("PORT").unwrap_or_else(|_| "10000".to_string());
    let addr = format!("0.0.0.0:{port}");

    let listener = match TcpListener::bind(&addr).await {
        Ok(l) => l,
        Err(e) => {
            eprintln!("[health] could not bind {addr}: {e}");
            return;
        }
    };
    println!("[health] listening on {addr}");

    loop {
        let (mut socket, _) = match listener.accept().await {
            Ok(pair) => pair,
            Err(_) => continue,
        };

        tokio::spawn(async move {
            // We don't parse the request — any GET to any path gets "ok".
            let mut buf = [0u8; 512];
            let _ = socket.read(&mut buf).await;

            let body = "ok";
            let response = format!(
                "HTTP/1.1 200 OK\r\nContent-Length: {}\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\n{}",
                body.len(),
                body
            );
            let _ = socket.write_all(response.as_bytes()).await;
        });
    }
}
