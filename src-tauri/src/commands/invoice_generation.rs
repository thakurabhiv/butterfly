use derive_typst_intoval::{IntoDict, IntoValue};
use serde::Deserialize;
use tauri::ipc::Response;
use typst::foundations::{Dict, IntoValue};
use typst_as_lib::TypstEngine;

// Embed template and font directly into the binary
static TEMPLATE: &str = include_str!("../../templates/invoice.typ");
static FONT: &[u8] = include_bytes!("../../resources/fonts/Roboto/Roboto-Regular.ttf");

#[derive(Deserialize, Clone, IntoValue, IntoDict)]
pub struct LineItem {
    name: String,
    price: String,
}

#[derive(Deserialize, Clone, IntoValue, IntoDict)]
pub struct ReceiptData {
    store_name: String,
    order_id: String,
    items: Vec<LineItem>,
    total: String,
}

// Required conversion for passing ReceiptData to compile_with_input
impl From<ReceiptData> for Dict {
    fn from(value: ReceiptData) -> Self {
        value.into_dict()
    }
}

#[tauri::command]
pub fn generate_pdf() -> Result<Response, String> {
    // let data = ReceiptData {
    //     store_name: "Sample Store".to_string(),
    //     order_id: "ORD-1001".to_string(),
    //     items: vec![
    //         LineItem {
    //             name: "Sample Item 1".to_string(),
    //             price: "12.50".to_string(),
    //         },
    //         LineItem {
    //             name: "Sample Item 2".to_string(),
    //             price: "7.25".to_string(),
    //         },
    //     ],
    //     total: "19.75".to_string(),
    // };

    // 1. Initialize the engine with your embedded template and fonts
    let engine = TypstEngine::builder()
        .main_file(TEMPLATE)
        .fonts(std::iter::once(FONT).chain(typst_assets::fonts()))
        .build();

    // 2. Compile the template
    let doc = engine
        .compile()
        // .compile_with_input(data)
        .output
        .map_err(|e| format!("Typst compilation error: {:?}", e))?;

    // 3. Export the compiled document to PDF bytes
    let pdf_bytes: Vec<u8> = typst_pdf::pdf(&doc, &Default::default())
        .map_err(|e| format!("PDF generation error: {:?}", e))?;

    // 4. Return raw binary bytes directly to the frontend
    Ok(Response::new(pdf_bytes))
}
