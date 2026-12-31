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

    // the address in the About box and the credits
    let original = std::fs::read("rsrc/Iconogram.rsrc").unwrap();
    let mut game = original.clone();
    let hidden = beige::rsrc::patch(
        &mut game,
        b"Pushpin Software, ??????????????????????????????????????",
        b"Pushpin Software, {address redacted}, Broken Arrow, OK  ",
    );
    assert_eq!(hidden, 2, "the address is not where it was");
    // the credits center it, so its length byte goes from 56 to 54
    beige::rsrc::patch(
        &mut game,
        b"\x38Pushpin Software, {",
        b"\x36Pushpin Software, {",
    );
    if game != original {
        std::fs::write("rsrc/Iconogram.rsrc", game).unwrap();
    }
}
