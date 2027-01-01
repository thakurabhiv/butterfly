mod commands;
mod connection;
mod constants;
mod db_ops;
mod migrations;
mod models;
mod schema;
mod state;
mod utils;
mod typst;

use state::AppState;
use tauri::Manager;

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    #[cfg(target_os = "linux")]
    if std::env::var_os("WEBKIT_DISABLE_DMABUF_RENDERER").is_none() {
        std::env::set_var("WEBKIT_DISABLE_DMABUF_RENDERER", "1");
    }
    tauri::Builder::default()
        .plugin(tauri_plugin_updater::Builder::new().build())
        .plugin(tauri_plugin_store::Builder::new().build())
        .plugin(tauri_plugin_opener::init())
        .plugin(
            tauri_plugin_log::Builder::new()
                .target(tauri_plugin_log::Target::new(
                    tauri_plugin_log::TargetKind::LogDir {
                        file_name: Some("logs".to_string()),
                    },
                ))
                .max_file_size(50_000)
                .rotation_strategy(tauri_plugin_log::RotationStrategy::KeepAll)
                .build(),
        )
        .plugin(tauri_plugin_process::init())
        .plugin(tauri_plugin_single_instance::init(|app, _, _| {
            let _ = app
                .get_webview_window("main")
                .expect("no main window")
                .set_focus();
        }))
        .plugin(tauri_plugin_shell::init())
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_store::Builder::new().build())
        .invoke_handler(tauri::generate_handler![
            commands::tax_details::find_all_tax_details,
            commands::tax_details::find_latest_tax_details,
            commands::tax_details::save_tax_details,
            commands::tax_details::update_tax_details,
            commands::tax_details::tax_details_get_all_fy,
            commands::tax_details::has_tax_details_for,
            commands::branch_owner_details::find_all_branch_owner_details,
            commands::branch_owner_details::save_branch_owner_details,
            commands::branch_owner_details::update_branch_owner_details,
            commands::product_details::find_all_product_details,
            commands::product_details::find_products,
            commands::product_details::get_multiple_products,
            commands::product_details::save_product_details,
            commands::product_details::update_product_details,
            commands::vendor_details::find_vendors,
            commands::vendor_details::find_all_vendors,
            commands::vendor_details::save_vendor_details,
            commands::vendor_details::update_vendor_details,
            commands::sales_invoice::sales_invoice_get_all_fy,
            commands::sales_invoice::get_sales_register,
            commands::sales_invoice::get_product_sales_report,
            commands::sales_invoice::next_invoice_id,
            commands::sales_invoice::save_invoice_data,
            commands::sales_invoice::update_invoice_data,
            commands::sales_invoice::find_sales_invoice_number,
            commands::sales_invoice::get_invoice_with_details,
            commands::sales_invoice::get_invoice_with_details_by_id,
            commands::common::get_qr_code,
            commands::common::find_states,
            commands::common::get_state,
            commands::common::log,
            commands::common::get_current_fy,
            commands::common::get_all_financial_year,
            commands::common::get_app_config,
            commands::common::save_app_ui_mode,
            commands::common::open_dialog_for_file_save,
            commands::common::write_file_content,
            commands::invoice_generation::generate_pdf,
            commands::invoice_generation::print_pdf,
            commands::invoice_generation::generate_sales_report_pdf,
            commands::invoice_generation::generate_report_pdf,
            commands::backup::authenticate_google_account_for_backup,
            commands::backup::get_next_backup_time,
            commands::backup::trigger_database_backup,
            commands::backup::backup_database,
        ])
        .setup(|app| {
            // first create a config file with basic template if not exists
            let config_path = match state::create_config_file_templ() {
                Ok(path) => path,
                Err(e) => {
                    log::error!("Error while creating config file template: {}", e);
                    return Err(e);
                }
            };
            // read the config file
            // add app state
            match state::read_app_config_file(config_path) {
                Ok(cfg) => {
                    app.manage(cfg);
                }
                Err(e) => {
                    log::error!("Error while reading config file: {}", e);
                    return Err(e);
                }
            };

            let state = app.state::<AppState>();
            let app_state = state.lock().unwrap();
            let connection = app_state.database.establish_connection()?;
            drop(app_state);
            match migrations::run_migrations(connection) {
                Ok(_) => {
                    log::debug!("Database migration run successfully!");
                }
                Err(e) => {
                    log::error!("Error while running database migrations: {}", e);
                    return Err("Error while running database migrations".into());
                }
            };

            let app_handle = app.app_handle().clone();
            tauri::async_runtime::spawn(async move {
                if let Err(err) = commands::backup::setup_auto_backup(app_handle).await {
                    log::error!("Failed to set up automatic database backup: {}", err);
                }
            });

            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
