use derive_typst_intoval::{IntoDict, IntoValue};
use tauri::ipc::Response;
use typst::foundations::{Dict, IntoValue};
use typst_as_lib::TypstEngine;

// Embed template and font directly into the binary
static TEMPLATE: &str = include_str!("../../templates/invoice.typ");
static FONT: &[u8] = include_bytes!("../../resources/fonts/Roboto/Roboto-Regular.ttf");

#[derive(Clone, IntoValue, IntoDict)]
struct InvoiceInput {
    data: String,
}

impl From<InvoiceInput> for Dict {
    fn from(value: InvoiceInput) -> Self {
        value.into_dict()
    }
}

#[tauri::command]
pub fn generate_pdf(json_data: String) -> Result<Response, String> {
    // 1. Initialize the engine with your embedded template and fonts
    let engine = TypstEngine::builder()
        .main_file(TEMPLATE)
        .fonts(std::iter::once(FONT).chain(typst_assets::fonts()))
        .with_package_file_resolver()
        .build();

    // 2. Compile the template with the supplied JSON data
    let doc = engine
        .compile_with_input(InvoiceInput { data: json_data })
        .output
        .map_err(|e| format!("Typst compilation error: {:?}", e))?;

    // 3. Export the compiled document to PDF bytes
    let pdf_bytes: Vec<u8> = typst_pdf::pdf(&doc, &Default::default())
        .map_err(|e| format!("PDF generation error: {:?}", e))?;

    // 4. Return raw binary bytes directly to the frontend
    Ok(Response::new(pdf_bytes))
}
