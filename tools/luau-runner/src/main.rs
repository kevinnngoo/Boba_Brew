// Minimal Luau runner for Boba Brew unit tests and the economy simulation.
// Usage: luau-runner <script.luau>   (run from the repo root)
// Module loading/`script` emulation lives in prelude.luau.
use mlua::{Function, Lua, Result, Table, Value};
use std::{env, fs};

fn main() {
    if let Err(e) = run() {
        eprintln!("{e}");
        std::process::exit(1);
    }
}

fn run() -> Result<()> {
    let args: Vec<String> = env::args().skip(1).collect();
    let lua = Lua::new();
    if args.first().map(|a| a == "--check").unwrap_or(false) {
        // Compile-only syntax check of every file given.
        let mut failed = 0;
        for f in &args[1..] {
            let src = fs::read_to_string(f).map_err(mlua::Error::external)?;
            if let Err(e) = lua.load(&src).set_name(f.as_str()).into_function() {
                eprintln!("SYNTAX {f}: {e}");
                failed += 1;
            }
        }
        println!("checked {} files, {} with syntax errors", args.len() - 1, failed);
        if failed > 0 { std::process::exit(1); }
        return Ok(());
    }
    let script = args.first().expect("usage: luau-runner <script.luau> | --check files...").clone();
    let g = lua.globals();
    g.set("__read", lua.create_function(|_, p: String| Ok(fs::read_to_string(p).ok()))?)?;
    g.set(
        "__load",
        lua.create_function(|lua, (src, name, envt): (String, String, Table)| {
            lua.load(&src).set_name(name).set_environment(envt).into_function()
        })?,
    )?;
    lua.load(include_str!("prelude.luau")).set_name("prelude").exec()?;
    let src = fs::read_to_string(&script).map_err(mlua::Error::external)?;
    let f: Function = lua.load(&src).set_name(script.as_str()).into_function()?;
    let _: Value = f.call(())?;
    Ok(())
}
