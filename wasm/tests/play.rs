use beige::app::App;
use beige::mac::{Event, Order};
use beige::rsrc::be16;
use iconogram::kept;

beige::record! {
    pub struct Puzzle {
        pub wide: usize,
        pub tall: usize,
        pub art_h: usize,
        pub art_v: usize,
        pub solution: [u32; 32],
        pub art: [u32; 32],
    }
}

fn times(saved: &[u8], puzzle: usize) -> i32 {
    be16(saved, 26 + 8 * (puzzle - 1))
}

struct Player {
    app: App,
    orders: Vec<Order>,
}

impl Player {
    fn new(saved: &[u8]) -> Player {
        let mut p = Player {
            app: iconogram::start(saved),
            orders: vec![],
        };
        p.app.host.borrow_mut().unseen = true;
        p.wait(30);
        p
    }
    fn wait(&mut self, ticks: u32) {
        for _ in 0..ticks {
            self.app.tick();
            while let Some(o) = self.app.next_order() {
                self.orders.push(o);
            }
        }
        assert_eq!(self.app.host.borrow().trouble, "");
    }
    fn click(&mut self, h: i32, v: i32) {
        self.app.mouse_move(h, v);
        self.wait(3);
        self.app.mouse_down(h, v, false);
        self.wait(4);
        self.app.mouse_up();
        self.wait(4);
    }
    fn key(&mut self, code: u8, ch: u8) {
        self.app.key(code, ch, true, false, false);
        self.wait(3);
        self.app.key(code, ch, false, false, false);
        self.wait(3);
    }
    fn menu(&mut self, title_h: i32, item: i32) {
        self.app.mouse_down(title_h, 10, false);
        self.wait(3);
        self.app.mouse_move(title_h + 5, 20 + 16 * item - 8);
        self.wait(30);
        self.app.mouse_up();
        self.wait(30);
    }
    fn saved(&self) -> Vec<u8> {
        self.app.host.borrow().saved.clone()
    }
    /// A checksum of the screen, from when it was the same as the port's, dot for dot, but for the icon in the menu bar.
    fn looks(&mut self, name: &str, right: u32) {
        self.app.host.borrow_mut().unseen = false;
        self.wait(1);
        self.app.host.borrow_mut().unseen = true;
        let sum = self
            .app
            .host
            .borrow()
            .frame
            .iter()
            .fold(0x811C9DC5u32, |a, &b| {
                (a ^ b as u32).wrapping_mul(0x01000193)
            });
        assert_eq!(format!("{name} {sum:08x}"), format!("{name} {right:08x}"));
    }
}

#[test]
fn every_puzzle_with_the_keyboard() {
    let mut g = Player::new(&[]);
    g.app.event(Event::Away(true));
    g.wait(5);
    let mut saved = g.saved();
    assert_eq!(saved.len(), 1588);
    for n in 0..162 {
        let p: Puzzle =
            beige::record::read(iconogram::forks().need(b"PICR", 128 + n as i32)).unwrap();
        let (folder, slot) = (n / 18, n % 18);
        saved[3] = folder as u8 + 1;
        saved[9 + 2 * folder] = slot as u8 + 1;
        let mut g = Player::new(&saved);
        g.key(36, 13);
        g.wait(10);
        g.key(36, 13);
        g.wait(30);
        g.key(124, 29);
        for v in 0..p.tall {
            for i in 0..p.wide {
                let h = if v % 2 == 0 { i } else { p.wide - 1 - i };
                if p.solution[v] >> (31 - h) & 1 != 0 {
                    g.key(49, 32);
                }
                if i + 1 < p.wide {
                    if v % 2 == 0 {
                        g.key(124, 29)
                    } else {
                        g.key(123, 28)
                    }
                }
            }
            g.key(125, 31);
        }
        g.wait(300);
        saved = g.saved();
        assert_eq!(
            (times(&saved, n + 1), kept(&saved)),
            (1, 0),
            "puzzle {}",
            n + 1
        );
        assert!(g.orders.contains(&Order::Play(206)));
    }
}

#[test]
fn the_mouse_and_the_menus() {
    let mut g = Player::new(&[]);
    g.looks("title", 0x0CFEA2E5);
    g.click(400, 337);
    g.looks("how", 0x982602A1);
    g.key(36, 13);
    g.wait(12);
    g.menu(25, 1);
    g.key(36, 13);
    g.wait(12);
    g.click(400, 223);
    g.looks("folder", 0x355FECF5);
    g.click(105, 188);
    g.wait(40);
    g.looks("board", 0x3CF3BC15);
    g.click(94, 304);
    g.wait(150);
    g.menu(50, 4);
    assert!(!g.app.done);
    g.key(36, 13);
    g.wait(60);
    assert!(g.app.done, "quits after Save");
    assert_eq!(kept(&g.saved()), 1);
    let mut g = Player::new(&g.saved());
    g.click(400, 299);
    g.wait(40);
    assert!(g.orders.contains(&Order::Play(208)), "Continue opens it");
}

#[test]
fn closing_the_tab_keeps_the_puzzle() {
    let mut g = Player::new(&[]);
    let hide = |g: &mut Player| {
        g.app.event(Event::Away(true));
        g.wait(1);
        g.app.event(Event::Away(false));
        g.wait(5);
        kept(&g.saved())
    };
    let open = |g: &mut Player, h| {
        g.click(h, 188);
        g.wait(40);
        g.key(124, 29);
        g.key(49, 32);
    };
    g.click(400, 223);
    open(&mut g, 105);
    assert_eq!(hide(&mut g), 1);
    let mut g = Player::new(&g.saved());
    g.click(400, 299);
    g.wait(40);
    g.click(57, 53);
    g.key(36, 13);
    g.wait(60);
    open(&mut g, 185);
    assert_eq!(hide(&mut g), 1, "the one that was put away stays");
}

#[test]
fn music_plays_on_during_alerts() {
    let mut g = Player::new(&[]);
    let mut quiet = 0;
    for i in 0..3000 {
        match i {
            600 => g.app.mouse_down(400, 337, false),
            604 => g.app.mouse_up(),
            _ => {}
        }
        g.wait(1);
        let mut out = [0.0; 800];
        g.app.music.borrow_mut().fill(&mut out, 48000.0);
        assert!(out.iter().all(|v| v.abs() <= 1.0));
        quiet = if out.iter().all(|v| *v == 0.0) {
            quiet + 1
        } else {
            0
        };
        assert!(quiet < 20, "silent at {i}");
    }
    for id in [200, 201, 202, 203, 205, 206, 207, 208, 209] {
        assert!(iconogram::sound(id).len() > 400);
    }
}

#[test]
fn the_christmas_card() {
    let mut g = Player::new(&[]);
    g.menu(25, 4);
    assert!(g.orders.contains(&Order::Play(300)));
    g.wait(560);
    g.looks("card", 0x57425654);
    g.click(300, 200);
    g.wait(60);
    let bell = "000000100000000001111100000001111111000001111111110000111111111000011111111100001111111110000111111111000111111111110111111111111111111111111110000011000000";
    for (k, _) in bell.match_indices('1') {
        assert!(!g.orders.contains(&Order::Play(301)));
        g.click(
            64 + 280 + 8 + k as i32 % 13 * 16,
            73 + 61 + 8 + k as i32 / 13 * 16,
        );
    }
    assert!(g.orders.contains(&Order::Play(301)));
    g.menu(50, 2);
    g.wait(20);
    assert!(!g.app.done);
    g.menu(25, 4);
    g.menu(50, 4);
    g.wait(20);
    assert!(g.app.done);
}

#[test]
fn the_card_plays_its_tunes() {
    for (id, seconds) in [(300, 24.0 * 60.0 / 190.0), (301, 32.0 * 60.0 / 260.0)] {
        let t = iconogram::sound(id);
        let long = t.len() as f32 / beige::sound::RATE;
        assert!(
            (long - seconds - 0.06).abs() < 0.01,
            "{id} takes {long} seconds"
        );
        assert!(t.iter().any(|&v| v > 170) && !t.contains(&255));
    }
}

#[test]
fn screens_of_other_sizes() {
    for (wide, tall) in [(960, 451), (560, 420), (1280, 700)] {
        let mut g = Player::new(&[]);
        g.app.resize(wide, tall);
        g.app.host.borrow_mut().unseen = false;
        g.wait(5);
        let host = g.app.host.borrow();
        assert_eq!(host.frame.len() as i32, wide * tall * 4);
        let dark = |h: i32, v: i32| host.frame[((v * wide + h) * 4) as usize] == 0;
        let (left, top) = (
            (wide - 488) / 2,
            (41 + (tall - 41 - 296) / 3).min(tall - 299),
        );
        assert!(top - 19 >= 20, "clear of the menu bar");
        assert!(
            (0..488).all(|i| dark(left + i, top + 296) && dark(left + i, top - 19)),
            "{wide} by {tall}"
        );
    }
}
