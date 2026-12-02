//! Which committed sections the driver opens as a heap (`OpenExistingHeapFromFileMapping`), by size: the title's
//! page pool is one section of 6.1 GiB, and run pool-inplace (2026-12-02) had it refused with E_INVALIDARG while
//! the in-place probe's sections of 2 and 64 MB open. For each size given in MiB: a section made with SEC_COMMIT,
//! opened, a buffer placed at its last 64 KiB, and the PC's commit before and after.
//!
//!     cargo run --release -p longroad-gpu --example section_heap [--no-open | --no-place | --address] [MiB ...]
//!
//! The commit of a section opened this way stays charged after the process
//! ends (2026-12-02, RTX 5080, driver of that day: +1,016 MB for each probe of
//! 1024 MiB; the PC's commit came back only at a restart). `--no-open`: the
//! section alone (the control); `--no-place`: opened, no buffer placed;
//! `--address`: private memory (VirtualAlloc) opened with
//! OpenExistingHeapFromAddress instead.
use std::ffi::c_void;

use windows::Win32::Foundation::HANDLE;
use windows::Win32::Graphics::Direct3D::D3D_FEATURE_LEVEL_12_0;
use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::DXGI_SAMPLE_DESC;
use windows::core::Interface;

fn commit_mb() -> u64 {
    use windows_sys::Win32::System::ProcessStatus::{K32GetPerformanceInfo, PERFORMANCE_INFORMATION};
    let mut info: PERFORMANCE_INFORMATION = unsafe { std::mem::zeroed() };
    info.cb = size_of::<PERFORMANCE_INFORMATION>() as u32;
    // SAFETY: a sized structure.
    unsafe { K32GetPerformanceInfo(&mut info, info.cb) };
    (info.CommitTotal as u64 * info.PageSize as u64) >> 20
}

fn main() -> windows::core::Result<()> {
    let flags: Vec<String> = std::env::args().skip(1).filter(|a| a.starts_with("--")).collect();
    let flag = |f: &str| flags.iter().any(|a| a == f);
    let sizes: Vec<u64> = std::env::args().skip(1).filter_map(|a| a.parse().ok()).collect();
    let sizes = if sizes.is_empty() { vec![64, 710, 1024, 2048, 4095, 4096, 4160, 6236] } else { sizes };
    let mut device: Option<ID3D12Device> = None;
    // SAFETY: plain device creation on the default adapter.
    unsafe { D3D12CreateDevice(None, D3D_FEATURE_LEVEL_12_0, &mut device)? };
    let device = device.expect("a device");
    let device3: ID3D12Device3 = device.cast()?;
    for mb in sizes {
        let size = mb << 20;
        let before = commit_mb();
        if flag("--address") {
            use windows_sys::Win32::System::Memory::{MEM_COMMIT, MEM_RELEASE, MEM_RESERVE, PAGE_READWRITE, VirtualAlloc, VirtualFree};
            // SAFETY: plain allocation.
            let at = unsafe { VirtualAlloc(std::ptr::null(), size as usize, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE) };
            let made = commit_mb();
            // SAFETY: the base of a whole allocation of ours.
            let opened = unsafe { device3.OpenExistingHeapFromAddress::<ID3D12Heap>(at) };
            println!("{mb:6} MiB private: {}; commit {before} -> {made} -> {} MB", opened.as_ref().map_or_else(|e| format!("REFUSED {e}"), |_| "opened".into()), commit_mb());
            drop(opened);
            // SAFETY: ours, no heap on it any more.
            unsafe { VirtualFree(at, 0, MEM_RELEASE) };
            continue;
        }
        // SAFETY: plain section creation.
        let section = unsafe {
            windows_sys::Win32::System::Memory::CreateFileMappingW(
                windows_sys::Win32::Foundation::INVALID_HANDLE_VALUE,
                std::ptr::null(),
                windows_sys::Win32::System::Memory::PAGE_READWRITE | windows_sys::Win32::System::Memory::SEC_COMMIT,
                (size >> 32) as u32,
                size as u32,
                std::ptr::null(),
            )
        };
        if section.is_null() {
            println!("{mb:6} MiB: no section ({})", std::io::Error::last_os_error());
            continue;
        }
        let made = commit_mb();
        if flag("--no-open") {
            println!("{mb:6} MiB: section made, not opened; commit {before} -> {made} MB");
            // SAFETY: our handle.
            unsafe { windows_sys::Win32::Foundation::CloseHandle(section) };
            continue;
        }
        // SAFETY: a live section handle of ours.
        let opened = unsafe { device3.OpenExistingHeapFromFileMapping::<ID3D12Heap>(HANDLE(section as *mut c_void)) };
        match opened {
            Ok(heap) => {
                // SAFETY: a live heap.
                let desc = unsafe { heap.GetDesc() };
                let buffer = D3D12_RESOURCE_DESC {
                    Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
                    Width: 64 << 10,
                    Height: 1,
                    DepthOrArraySize: 1,
                    MipLevels: 1,
                    SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
                    Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
                    Flags: D3D12_RESOURCE_FLAG_ALLOW_CROSS_ADAPTER,
                    ..Default::default()
                };
                let mut placed: Option<ID3D12Resource> = None;
                // SAFETY: a buffer inside the heap.
                let made_buffer = if flag("--no-place") { Ok(()) } else { unsafe {
                    device.CreatePlacedResource(&heap, size - (64 << 10), &buffer, D3D12_RESOURCE_STATE_COMMON, None, &mut placed)
                } };
                println!(
                    "{mb:6} MiB: opened, heap of {} MiB; a buffer at its end: {}; commit {before} -> {made} -> {} MB",
                    desc.SizeInBytes >> 20,
                    made_buffer.map_or_else(|e| format!("REFUSED {e}"), |()| "ok".into()),
                    commit_mb()
                );
            }
            Err(e) => println!("{mb:6} MiB: REFUSED {e}; commit {before} -> {made} MB"),
        }
        // SAFETY: our handle.
        unsafe { windows_sys::Win32::Foundation::CloseHandle(section) };
    }
    Ok(())
}
