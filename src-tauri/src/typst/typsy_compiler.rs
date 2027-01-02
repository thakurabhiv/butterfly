use typst::syntax::{RootedPath, VirtualPath, VirtualRoot};

use crate::typst::typst_world;

static FONT_DATA: &[&[u8]] = &[
    include_bytes!("../../resources/fonts/Roboto/Roboto-Regular.ttf"),
    include_bytes!("../../resources/fonts/Roboto/Roboto-Bold.ttf"),
    include_bytes!("../../resources/fonts/Roboto/Roboto-Italic.ttf"),
    include_bytes!("../../resources/fonts/Roboto/Roboto-BoldItalic.ttf"),
];

const WATERMARK_PRELUDE: &str = r##"
#let watermark(content) = place(center + horizon, content)

#set page(background: watermark(text(size: 56pt, weight: "bold", fill: rgb("#e3e4f0"))[BUTTERFLY]))
"##;

pub struct TypstCompiler {
    world: typst_world::MinimalWorld,
}

impl TypstCompiler {
    pub fn new() -> Self {
        Self {
            world: typst_world::MinimalWorld::new("", FONT_DATA)
        }
    }

    pub fn compile_pdf(&self, main_code: &str, data: Option<String>) -> Result<Vec<u8>, String> {
        let source = format!("{WATERMARK_PRELUDE}\n{main_code}");
        self.world.set_main_source(&source);

        if let Some(data_str) = data {
            let data_path = RootedPath::new(
                VirtualRoot::Project,
                VirtualPath::new("data.json").expect("data.json is a valid virtual path"),
            );

            let data_id = data_path.intern();
            self.world.add_files(data_id, data_str.into_bytes());
        }

        let document = typst::compile(&self.world)
            .output
            .map_err(|err| format!("{err:?}"))?;

        typst_pdf::pdf(&document, &Default::default())
            .map_err(|err| format!("{err:?}"))
    }
}