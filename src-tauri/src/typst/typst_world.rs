use std::{collections::HashMap, path::PathBuf, sync::Mutex};

use chrono::{DateTime, Datelike, FixedOffset, Local, Timelike};
use include_dir::{Dir, include_dir};
use typst::{
    Library, LibraryExt, World,
    diag::{
        FileError, FileResult, PackageError
    },
    foundations::{
        Bytes, Datetime, Duration
    },
    syntax::{
        FileId, RootedPath, Source, VirtualPath, VirtualRoot
    },
    text::{
        Font, FontBook
    },
    utils::LazyHash
};

static PACKAGES: Dir<'_> = include_dir!("$CARGO_MANIFEST_DIR/packages");

pub struct MinimalWorld{
    library: LazyHash<Library>,
    book: LazyHash<FontBook>,
    fonts: Vec<Font>,
    main: FileId,
    sources: Mutex<HashMap<FileId, Source>>,
    files: Mutex<HashMap<FileId, Bytes>>,
}

impl MinimalWorld {
    pub fn new(main_code: &str, font_files: &[&[u8]]) -> Self {
        // 1. Build the fontbook and parse Font objects
        let mut book = FontBook::new();
        let mut fonts = Vec::new();
        for data in font_files {
            let buffer = Bytes::new(data.to_vec());

            for font in Font::iter(buffer) {
                book.push(font.info().clone());
                fonts.push(font);
            }
        }

        // 2. Register the main virtual source file
        let main_path = RootedPath::new(
            VirtualRoot::Project,
            VirtualPath::new("main.typ").expect("main.typ is a valid virtual path"),
        );
        let main = main_path.intern();
        let source = Source::new(main, main_code.to_owned());

        let mut sources = HashMap::new();
        sources.insert(main, source);

        MinimalWorld {
            library: LazyHash::new(Library::default()),
            book: LazyHash::new(book),
            fonts,
            main,
            sources: Mutex::new(sources),
            files: Mutex::new(HashMap::new()),
        }
    }

    // Helper to register additional in memory files
    pub fn add_files(&self, id: FileId, data: Vec<u8>) {
        self.files.lock().unwrap().insert(id, Bytes::new(data));
    }

    pub fn set_main_source(&self, typst_code: &str) {
        let source = Source::new(self.main, typst_code.to_owned());
        self.sources.lock().unwrap().insert(self.main, source);
    }
}

impl World for MinimalWorld {
    fn library(&self) ->  &LazyHash<Library>  {
        &self.library
    }

    fn book(&self) ->  &LazyHash<FontBook>  {
        &self.book
    }

    fn main(&self) -> FileId {
        self.main
    }

    fn source(&self, id: FileId) -> FileResult<Source>  {
        // Return cached source if available
        if let Some(source) = self.sources.lock().unwrap().get(&id) {
            return Ok(source.clone());
        }

        let bytes = self.file(id)?;
        let text = std::str::from_utf8(&bytes).map_err(|_| FileError::InvalidUtf8)?;
        let source = Source::new(id, text.to_string());

        self.sources.lock().unwrap().insert(id, source.clone());
        Ok(source)
    }

    fn file(&self, id: FileId) -> FileResult<Bytes>  {
        // 1. check binary cache file
        if let Some(bytes) = self.files.lock().unwrap().get(&id) {
            return Ok(bytes.clone());
        }

        // 2. If 'source' already hoolds this file, expose its text as bytes
        if let Some(source) = self.sources.lock().unwrap().get(&id) {
            return Ok(Bytes::from_string(source.text().to_string()));
        }

        // 3. Resolve `@preview/...` packages from the embedded `include_dir!` directory
        if let VirtualRoot::Package(spec) = id.root() {
            let mut path = PathBuf::from(format!(
                "{}/{}/{}",
                spec.namespace, spec.name, spec.version
            ));
            path.push(id.vpath().get_without_slash());

            println!("id.vpath().get_without_slash(): {}", id.vpath().get_without_slash());

            let embedded_file = PACKAGES
                .get_file(&path)
                .ok_or_else(|| FileError::Package(PackageError::NotFound(spec.clone())))?;

            let bytes = Bytes::new(embedded_file.contents().to_vec());
            self.files.lock().unwrap().insert(id, bytes.clone());
            return Ok(bytes);
        }

        Err(FileError::NotFound(id.vpath().get_with_slash().into()))
    }

    fn font(&self, index: usize) -> Option<Font>  {
        self.fonts.get(index).cloned()
    }

    fn today(&self, offset: Option<Duration>) -> Option<Datetime>  {
        let now = Local::now();
        let naive = match offset {
            None => now.naive_local(),
            Some(duration) => {
                let seconds = duration.seconds().round() as i32;
                let fixed_offset = FixedOffset::east_opt(seconds)?;

                DateTime::<FixedOffset>::from_naive_utc_and_offset(now.naive_utc(), fixed_offset).naive_local()
            }
        };

        Datetime::from_ymd_hms(
            naive.year(),
            naive.month().try_into().ok()?,
            naive.day().try_into().ok()?,
            naive.hour().try_into().ok()?,
            naive.minute().try_into().ok()?,
            naive.second().try_into().ok()?,
        )
    }
}