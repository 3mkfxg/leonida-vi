//! Holds `MiB` of the card's own memory for `seconds`, so that a run beside
//! it gets a smaller budget from the system: a 16 GB card made to behave as
//! one that is full, as a player's was at 4K while driving (Sany,
//! 2026-12-02: 14.2-16.4 GB in use of a budget of 14.5 for 16 minutes).
//! Unlike `LONGROAD_VRAM_BUDGET_MB`, which only moves the layer's own lines,
//! the system really has less to give, and moves memory to the PC's when the
//! run goes over.
//!
//!     cargo run --release -p longroad-gpu --example vram_hog [MiB] [seconds]
use windows::Win32::Graphics::Direct3D::D3D_FEATURE_LEVEL_12_0;
use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::DXGI_SAMPLE_DESC;

fn main() -> windows::core::Result<()> {
    let mut args = std::env::args().skip(1);
    let mb: u64 = args.next().and_then(|a| a.parse().ok()).unwrap_or(3072);
    let seconds: u64 = args.next().and_then(|a| a.parse().ok()).unwrap_or(3600);
    let mut device: Option<ID3D12Device> = None;
    // SAFETY: plain device creation on the default adapter.
    unsafe { D3D12CreateDevice(None, D3D_FEATURE_LEVEL_12_0, &mut device)? };
    let device = device.expect("a device");
    const PIECE: u64 = 256;
    let mut held = Vec::new();
    for _ in 0..mb.div_ceil(PIECE) {
        let desc = D3D12_RESOURCE_DESC {
            Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
            Width: PIECE << 20,
            Height: 1,
            DepthOrArraySize: 1,
            MipLevels: 1,
            SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
            Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
            ..Default::default()
        };
        let heap = D3D12_HEAP_PROPERTIES { Type: D3D12_HEAP_TYPE_DEFAULT, ..Default::default() };
        let mut buffer: Option<ID3D12Resource> = None;
        // SAFETY: plain creation; committed resources are resident when made.
        unsafe {
            device.CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, D3D12_RESOURCE_STATE_COMMON, None, &mut buffer)?
        };
        held.push(buffer);
    }
    println!("holding {} MiB of the card's memory for {seconds} s", held.len() as u64 * PIECE);
    std::thread::sleep(std::time::Duration::from_secs(seconds));
    Ok(())
}
