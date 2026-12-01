fn main() {
    println!("cargo:rustc-link-arg-cdylib=/DELAYLOAD:longroad-probe-delayed.dll");
    println!("cargo:rustc-link-lib=delayimp");
}
