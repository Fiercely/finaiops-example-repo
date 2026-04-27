use std::time::Duration;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let mut tick = tokio::time::interval(Duration::from_secs(10));

    loop {
        tick.tick().await;
        // Simple synthetic work loop for autoscaling and cost-observability examples.
        println!("worker tick: processed synthetic job batch");
    }
}
