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
