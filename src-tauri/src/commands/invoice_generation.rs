use std::{
    fs,
    process::Command,
    time::{SystemTime, UNIX_EPOCH},
};
use std::sync::{LazyLock, Mutex};

use tauri::ipc::Response;

static TYPST_COMPILER: LazyLock<Mutex<crate::typst::typsy_compiler::TypstCompiler>> =
    LazyLock::new(|| Mutex::new(crate::typst::typsy_compiler::TypstCompiler::new()));

#[tauri::command]
pub fn generate_pdf(json_data: String) -> Result<Response, String> {
    let compiler = TYPST_COMPILER
        .lock()
        .map_err(|error| format!("Failed to lock Typst compiler: {error}"))?;
    let pdf = compiler.compile_pdf(
        include_str!("../../templates/invoice.typ"),
        Some(json_data),
    )?;

    Ok(Response::new(pdf))
}

#[tauri::command]
pub async fn print_pdf(pdf_content: Vec<u8>) -> Result<(), String> {
    tokio::task::spawn_blocking(move || print_pdf_blocking(pdf_content))
        .await
        .map_err(|error| format!("Print task failed: {error}"))?
}

fn print_pdf_blocking(pdf_content: Vec<u8>) -> Result<(), String> {
    let timestamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|error| format!("Failed to create print file name: {error}"))?
        .as_millis();
    let path = std::env::temp_dir().join(format!("butterfly-invoice-{}-{timestamp}.pdf", std::process::id()));

    fs::write(&path, pdf_content).map_err(|error| format!("Failed to create print file: {error}"))?;

    let result = print_file(&path);
    let _ = fs::remove_file(&path);
    result
}

#[cfg(any(target_os = "linux", target_os = "macos"))]
fn print_file(path: &std::path::Path) -> Result<(), String> {
    let status = Command::new("lp")
        .arg(path)
        .status()
        .map_err(|error| format!("Unable to start the system printer: {error}"))?;

    if status.success() {
        return Ok(());
    }

    let printers = Command::new("lpstat")
        .arg("-p")
        .output()
        .map_err(|error| format!("Unable to inspect configured printers: {error}"))?;
    let printer = String::from_utf8_lossy(&printers.stdout)
        .lines()
        .find_map(|line| line.strip_prefix("printer "))
        .and_then(|line| line.split_whitespace().next())
        .map(str::to_owned);

    let Some(printer) = printer else {
        return Err(
            "No printer is configured. Add a system printer before printing invoices.".to_string(),
        );
    };

    let status = Command::new("lp")
        .args(["-d", &printer])
        .arg(path)
        .status()
        .map_err(|error| format!("Unable to start the system printer: {error}"))?;

    if status.success() {
        Ok(())
    } else {
        Err(format!(
            "The configured printer '{printer}' rejected the document (status: {status})"
        ))
    }
}

#[cfg(target_os = "windows")]
fn print_file(path: &std::path::Path) -> Result<(), String> {
    let path = path
        .to_str()
        .ok_or_else(|| "The temporary print path is invalid".to_string())?;
    let escaped_path = path.replace('\'', "''");
    let status = Command::new("powershell")
        .args([
            "-NoProfile",
            "-Command",
            &format!("Start-Process -FilePath '{escaped_path}' -Verb Print -Wait"),
        ])
        .status()
        .map_err(|error| format!("Unable to start the system printer: {error}"))?;

    if status.success() {
        Ok(())
    } else {
        Err(format!("The system printer rejected the document (status: {status})"))
    }
}

#[tauri::command]
pub fn generate_sales_report_pdf(json_data: String) -> Result<Response, String> {
    let compiler = TYPST_COMPILER
        .lock()
        .map_err(|error| format!("Failed to lock Typst compiler: {error}"))?;
    let pdf = compiler.compile_pdf(
        include_str!("../../templates/sales_register.typ"),
        Some(json_data),
    )?;

    Ok(Response::new(pdf))
}

#[tauri::command]
pub fn generate_report_pdf(json_data: String) -> Result<Response, String> {
    let compiler = TYPST_COMPILER
        .lock()
        .map_err(|error| format!("Failed to lock Typst compiler: {error}"))?;
    let pdf = compiler.compile_pdf(include_str!("../../templates/report.typ"), Some(json_data))?;

    Ok(Response::new(pdf))
}
