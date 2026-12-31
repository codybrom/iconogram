use beige::app::App;
use beige::code::Program;
use beige::hypercard::Show;
use beige::mac::Menu;
use beige::rsrc::{be16, Forks};
use beige::sound::snd;
use beige::stack::Stack;
use std::sync::LazyLock;

static GAME: &[u8] = include_bytes!("../rsrc/Iconogram.rsrc");
static CARD: LazyLock<Stack> =
    LazyLock::new(|| Stack::read(include_bytes!("../rsrc/MerryChristmas.data")));
const CARD_TUNES: i32 = 300;

beige::program!(start);

pub fn forks() -> Forks {
    Forks(vec![GAME])
}

pub fn sound(id: i32) -> &'static [u8] {
    if id >= CARD_TUNES {
        CARD.tune((id - CARD_TUNES) as usize)
    } else {
        snd(&forks(), id)
    }
}

fn card(menus: &[Menu]) -> Show {
    Show {
        stack: &CARD,
        forks: Forks(vec![include_bytes!("../rsrc/MerryChristmas.rsrc")]),
        window: 0,
        title: "Merry Christmas",
        sound: menus.iter().any(|m| m.id == 131 && m.items[3].checked),
        first_tune: CARD_TUNES,
        close: (129, 2),
        quit: (129, 4),
        arrows: [2010, 2011],
    }
}

/// The number of the puzzle that was put away, or 0.
pub fn kept(saved: &[u8]) -> i32 {
    saved.get(1322..1324).map_or(0, |b| be16(b, 0))
}

pub fn start(saved: &[u8]) -> App {
    let program = Program {
        forks: forks(),
        progress: "Iconogram Preferences",
        smallest: (560, 420),
        sound,
        stacks: vec![("Merry Christmas", card)],
        may_keep: |old, new| kept(old) == 0 || kept(old) == kept(new),
    };
    program.app(saved)
}
