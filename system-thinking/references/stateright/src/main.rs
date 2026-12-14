//! A rule about the order of events, checked over every interleaving with Stateright.
//! Example: a bounded queue whose overflow switch sends work inline above `hi` and back to the
//! queue at or below `lo` (hysteresis). Replace State, Action and the properties with your rules.
//!
//!   cargo run --release              check every rule, print a path that breaks each broken one
//!   cargo run --release -- explore   browse the states on localhost:3000

use stateright::{Checker, Expectation, Model, Property};

#[derive(Clone)]
struct Overflow { cap: u8, hi: u8, lo: u8, arrivals: u8 }

#[derive(Clone, Debug, Hash, PartialEq, Eq)]
struct State { queued: u8, inline: bool, arrived: u8, done: u8, refused: u8 }

#[derive(Clone, Debug, PartialEq)]
enum Action { Arrive, Drain }

impl Model for Overflow {
    type State = State;
    type Action = Action;
    fn init_states(&self) -> Vec<State> {
        vec![State { queued: 0, inline: false, arrived: 0, done: 0, refused: 0 }]
    }
    fn actions(&self, s: &State, out: &mut Vec<Action>) {
        if s.arrived < self.arrivals { out.push(Action::Arrive) }
        if s.queued > 0 { out.push(Action::Drain) }
    }
    fn next_state(&self, s: &State, a: Action) -> Option<State> {
        let mut n = s.clone();
        match a {
            Action::Arrive => {
                n.arrived += 1;
                if n.inline { n.done += 1 } else if n.queued < self.cap { n.queued += 1 } else { n.refused += 1 }
            }
            Action::Drain => { n.queued -= 1; n.done += 1 }
        }
        let want = if n.queued >= self.hi { true } else if n.queued <= self.lo { false } else { n.inline };
        n.inline = want;
        Some(n)
    }
    fn properties(&self) -> Vec<Property<Self>> {
        vec![
            Property::always("every arrival is done, queued or refused, once", |_, s: &State| {
                s.arrived == s.done + s.queued + s.refused
            }),
            Property::always("the queue never passes its cap", |m: &Overflow, s: &State| s.queued <= m.cap),
            Property::always("nothing is refused", |_, s: &State| s.refused == 0),
            Property::sometimes("work runs inline", |_, s: &State| s.inline),
        ]
    }
}

fn check(name: &str, m: Overflow) {
    let c = m.clone().checker().spawn_bfs().join();
    println!("\n## {name}: {} states", c.unique_state_count());
    for p in m.properties() {
        let found = c.discovery(p.name);
        let broken = match p.expectation { Expectation::Sometimes => found.is_none(), _ => found.is_some() };
        println!("{} {}", if broken { "BROKEN" } else { "ok    " }, p.name);
        if let (true, Some(path)) = (broken, found) { println!("       {:?}", path.into_actions()) }
    }
}

fn main() {
    let m = Overflow { cap: 4, hi: 3, lo: 1, arrivals: 8 };
    if std::env::args().nth(1).as_deref() == Some("explore") { m.checker().serve("localhost:3000"); return; }
    check("with hysteresis (on at 3, off at 1)", m.clone());
    check("switch set above the queue cap (on at 5, cap 4)", Overflow { hi: 5, ..m });
}
