use axum::{extract::State, routing::get, Json, Router};
use serde::Serialize;
use std::net::SocketAddr;
use std::sync::Arc;

#[derive(Clone)]
struct AppState {
    service_name: Arc<String>,
}

#[derive(Serialize)]
struct HealthResponse {
    status: String,
    service: String,
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let state = AppState {
        service_name: Arc::new("api".to_string()),
    };

    let app = Router::new()
        .route("/healthz", get(healthz))
        .route("/cost-hint", get(cost_hint))
        .with_state(state);

    let addr = SocketAddr::from(([0, 0, 0, 0], 8000));
    let listener = tokio::net::TcpListener::bind(addr).await?;

    axum::serve(listener, app).await?;
    Ok(())
}

async fn healthz(State(state): State<AppState>) -> Json<HealthResponse> {
    Json(HealthResponse {
        status: "ok".to_string(),
        service: (*state.service_name).clone(),
    })
}

async fn cost_hint() -> Json<serde_json::Value> {
    Json(serde_json::json!({
        "message": "Use requested vs actual CPU/memory from OpenCost to estimate spend per service."
    }))
}
