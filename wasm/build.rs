fn main() {
    let release = "https://github.com/codybrom/iconogram/releases/latest/download";
    beige::fetch::fetch(
        &format!("{release}/Iconogram-1.0.sit.hqx"),
        "Iconogram",
        "rsrc/Iconogram",
    );
    beige::fetch::fetch(
        &format!("{release}/Merry-Christmas.bin"),
        "Merry Christmas",
        "rsrc/MerryChristmas",
    );
}
