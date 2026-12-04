
library(shiny)
library(tidyverse)

#Game outline

hero_template <- list(
  knight = list(name = "Knight", hp = 110, attack = 6, defense = 9, intellect = 4,
                speed = 5, level = 1, blurb = "A tough and steady warrior dedicated to serving the kingdom.
                Able to absorb punishing blows and strike back with heavy physical attacks."),
  mage   = list(name = "Mage", hp = 85, attack = 2, defense = 4, intellect = 10,
                speed = 6, level = 1, blurb = "A scholarly academic attuned to the powers of the arcane.
                Not very durable, but can mow down enemies with powerful magic attacks."),
  assassin = list(name = "Assassin", hp = 80, attack = 7, defense = 6, intellect = 4,
                  speed = 9, level = 1, blurb = "A swift and deadly rogue from the capital city's underground.
                Relies on speed and both physical and magic attacks to eviscerate foes."),
  berserker = list(name = "Berserker", hp = 90, attack = 8, defense = 4, intellect = 2,
                   speed = 7, level = 1, blurb = "A ferocious combatant who fights for the thrill of the hunt.
                Utilizes intimidation and overwhelming physical power to shred through monsters.")
)

enemies_template <- data.frame( 
  name    = c("Slime", "Goblin", "Skeleton", "Cultist", "Stone Golem", "Wraith"), #maybe add a few more?
  hp      = c(40, 60, 60, 50, 70, 60),
  attack  = c(4, 6, 5, 6, 7, 6), #modify these to match the <= 10 base stats from above
  phys_defense = c(2, 2, 4, 1, 7, 11), #simulating wraith invis with just insanely high physical defense
  mag_defense = c(1, 2, 2, 5, 3, 7), 
  speed = c(3, 4, 5, 5, 2, 6),
  xp = c(30, 45, 60, 65, 80, 85),
  stringsAsFactors = FALSE
) 

boss <- data.frame(
  name = "Ember Dragon",
  hp = 135,
  attack = 9,
  phys_defense = 7,
  mag_defense = 7,
  speed = 7,
  xp = NA,
  stringsAsFactors = FALSE
)

#TODO: implement a way to randomize the grunt waves per run, but keeping corresponding stats for the same enemy intact
#maybe create a function that creates a vector of enemy names by randomly sampling the set of names (excluding boss)

moves <- tribble( #move names are placeholders, replace once we know actual moves
  ~owner,         ~id,              ~label,            ~type,                    ~power,
  "knight",       "slash",          "Slash",           "physical",               1.0,
  "knight",       "shield_bash",    "Shield Bash",     "physical+condition_st",  0.7,
  "knight",       "spear_throw",    "Spear Throw",     "physical",               1.6,
  "knight",       "guard",          "Guard",           "special",                0.0,
  "mage",         "fireball",       "Fireball",        "magic",                  1.1,
  "mage",         "ice_shard",      "Ice Shard",       "magic",                  1.0,    
  "mage",         "power_boost",    "Power Boost",     "stat",                   0.0,
  "mage",         "sleep_fog",      "Sleep Fog",       "condition_sl",           0.0,
  "assassin",     "backstab",       "Backstab",        "physical",               1.0,
  "assassin",     "shadow_bolt",    "Shadow Bolt",     "magic",                  1.0,
  "assassin",     "agility",        "Agility",         "stat",                   0.0,
  "assassin",     "smoke_bomb",     "Smoke Bomb",      "special",                0.0,
  "berserker",    "frenzy_chop",    "Frenzy Chop",     "physical",               0.9,
  "berserker",    "bloodlust_roar", "Bloodlust Roar",  "stat",                   0.0,
  "berserker",    "body_slam",      "Body Slam",       "physical",               1.0,
  "berserker",    "reckless_strike", "Reckless Strike", "physical",              1.8,
  "Slime",        "tackle",         "Tackle",          "physical",               1.0,
  "Slime",        "acid_spit",      "Acid Spit",       "physical+stat",          0.5,
  "Goblin",       "cowards_ret",    "Coward's Retreat","stat+heal",              0.0,
  "Goblin",       "rusty_shiv",     "Rusty Shiv",      "physical",               1.0,
  "Skeleton",     "bone_bash",      "Bone Bash",       "physical",               1.2,
  "Cultist",      "staff_strike",   "Staff Strike",    "physical",               0.5, #im simulating difference between physical and magical with this, easier than making 2 stats
  "Cultist",      "dark_siphon",    "Dark Siphon",     "physical+heal",          1.0,
  "Stone Golem",  "boulder_smash",  "Boulder Smash",   "physical",               1.5,
  "Stone Golem",  "harden",         "Harden",          "stat",                   0.0,     
  "Wraith",       "chilling_touch", "Chilling Touch",  "physical",               1.5, #higher number for ignore defense ig
  "Ember Dragon", "rending_claw",   "Rending Claw",    "physical+condition_p",   1.0,         
  "Ember Dragon", "scorching_br",   "Scorching Breath","physical",               1.3,
  "Ember Dragon", "tail_sweep",     "Tail Sweep",      "physical+condition_st",  1.0,
  "Ember Dragon", "ash_cloud",      "Ash Cloud",       "stat",                   0
)


move_descriptions <- c(
  slash = "Reliable damage (1.0x); stronger after Guard",
  shield_bash = "Weaker damage (0.7x); 60% stun chance",
  spear_throw = "High damage (1.6x); 25% extra miss chance",
  fireball = "Strong magic attack (1.1x power)",
  ice_shard = "Magic attack (1.0x); slows and weakens the next 2 enemy attacks",
  power_boost = "Raises intellect damage by 25% per stage",
  sleep_fog = "Puts enemy to sleep (Dragon can resist)",
  backstab = "35% critical chance; bonus after Smoke Bomb",
  shadow_bolt = "Magic attack; lowers physical defense by 2 stages",
  agility = "Raises speed; +35% dodge chance for 3 attacks",
  frenzy_chop = "Quick attack (0.9x); big bonus after Bloodlust Roar",
  bloodlust_roar = "Lowers enemy attack; empowers your next attack",
  body_slam = "Strong physical attack (1.0x power)",
  reckless_strike = "Very strong (1.8x); 25% extra miss chance and 4 recoil HP",
  smoke_bomb = "Reduce next incoming hit; empower Backstab",
  guard = "Halve next hit; empower next Slash"
)

# items sold by the merchant between battles
items <- data.frame(
  id = c("healing", "strength", "shield", "antidote"),
  name = c("Healing Potion", "Strength Potion", "Shield Potion", "Antidote"),
  price = c(30, 25, 25, 20),
  limit = c(2, 3, 3, 2),
  description = c("Restore 30 HP.", "25% extra damage for your next 3 attacks.",
                  "Halve damage from the next 2 enemy hits.",
                  "Remove poison, stun and sleep."),
  stringsAsFactors = FALSE
)

story_intro <- paste(
  ""Dear Hero, after saving Professor Sparks, you were hit by an oncoming truck. Fortunately, a goddess saved your soul and grants you a quest to save her world and rescue the sleeping queen and princess from the Ember Dragon king",
  "Pick a hero, eliminate five enemies, and slay the Ember Dragon to save our world."
)

#In-game functions

calc_damage <- function(attack, defense, mult = 1, power) {
  stopifnot(is.numeric(attack), is.numeric(defense), is.numeric(mult))
  a <- attack * mult * power #1 for normal, 1.5 for crit if we do that
  raw <- a * (10/(10 + defense)) * runif(1, 0.8, 1.2)
  return (max(1, round(raw)))
}

calc_xp_needed <- function(level) {
  return(50 + (level - 1) * 25)
}

hp_bar <- function(current, max_hp, colour, label = " HP") {
  pct <- max(0, round(100 * current / max_hp))
  pct <- min(100, pct)
  if (label == " HP" && colour != "#e53935") {
    if (pct > 50) {
      colour <- "#4caf50"
    } else if (pct > 25) {
      colour <- "#ffca28"
    } else {
      colour <- "#e53935"
    }
  }
  div(class = "bar-outer",
      div(class = "bar-inner",
          style = paste0("width:", pct, "%; background:", colour, ";")),
      span(class = "bar-label", paste0(max(0, current), " / ", max_hp, label)))
}

get_moves <- function(owner) {
  return(moves[moves$owner == owner, ])
}

stat_badges <- function(values, effects) {
  lapply(seq_along(values), function(i) {
    if (values[i] == 0) return(NULL)
    label <- names(values)[i]
    amount <- values[i]
    color <- if (amount > 0) "buff" else "debuff"
    change <- if (amount > 0) "raised" else "lowered"
    tags$span(
      class = paste("status", color),
      `data-tip` = paste0(label, " ", change, " by ", abs(amount),
                          " stage(s). ", effects[i]),
      paste0(label, if (amount > 0) " +" else " ", amount)
    )
  })
}

# Run summary stat tracking:

# Makes a table from the battle log
get_hits <- function(battle_log, hero_name) {
  turn <- cumsum(str_detect(battle_log, "^Turn ")) #counts turns

  # Damage lines: "(HERO) uses (MOVE) on (ENEMY) for (NUMBER) damage."
  is_hit <- str_detect(battle_log, " uses ") & str_detect(battle_log, " damage\\.$")

  # Find critical hit lines; they follow attack lines
  next_line <- c(battle_log[-1], "")
  is_crit <- str_detect(next_line, "^Critical hit")

  hit_lines <- battle_log[is_hit]
  
  tibble(
    turn = turn[is_hit],
    hero_attacked = startsWith(hit_lines, hero_name),  # TRUE if the hero landed the hit
    damage = parse_number(str_extract(hit_lines, "\\d+ damage")),
    crit = is_crit[is_hit]
  )
}

# Lucky or unlucky?
lucky <- function(critical_hits, hits) {
  if (hits < 5) return("Insufficient sample size. Professor Sparks declines to comment.")

  expected <- hits * 0.2
  if (critical_hits >= expected) {
    chance <- 1 - pbinom(critical_hits - 1, hits, 0.2)  # chance of this many or MORE
  } else {
    chance <- pbinom(critical_hits, hits, 0.2)  # chance of this many or FEWER
  }
  pct <- paste0(round(chance * 100), "%")

  if (chance >= 0.25) {
    "Expected; Right where the binomial distribution said it would be."
  } else if (critical_hits >= expected) {
    paste0("Lucky! Only a ", pct, " chance of critting this much.")
  } else {
    paste0("Unlucky :( Only a ", pct, " chance of critting this little. Not a skill issue, just variance.")
  }
}

# ---------- UI ----------

ui <- fluidPage(
  tags$head(tags$style(HTML("
    body { background:#1b1b2f; color:#eee; font-family: Georgia, serif; }
    .card { background:#2b2b4a; border-radius:10px; padding:15px; margin:8px;
            text-align:center; }
    .bar-outer { position:relative; background:#444; border-radius:6px;
                 height:22px; margin:4px 0 10px 0; }
    .bar-inner { height:100%; border-radius:6px; transition: width 0.3s ease; }
    .bar-label { position:absolute; top:0; left:0; right:0; text-align:center;
                 font-size:13px; line-height:22px; }
    .log { background:#111; border-radius:8px; padding:10px; min-height:90px; max-height:200px;
           overflow-y:auto; font-family: monospace; font-size:13px;
           line-height:1.7; border:1px solid #555; }
    .btn-move { margin:4px; }
    .move-choice { display:inline-block; vertical-align:top; width:44%; max-width:230px; margin:5px; padding:10px 6px;
                   background:#343451; border-radius:8px; min-height:86px; }
    .move-choice .btn { min-width:125px; }
    .move-desc { font-size:12px; color:#ccc; margin-top:5px; }
    .action-panel { background:#252540; border-radius:10px; padding:12px;
                    margin:12px auto; max-width:560px; }
    .hero-select { max-width:560px; margin:15px auto; text-align:center; }
    .hero-select .form-group { max-width:300px; margin:0 auto 15px auto; }
    .stat-item { background:#202039; border-radius:6px; padding:9px; margin:4px 0; }
    .level-info { color:#c9c9db; margin-bottom:12px; }
    .status-row { margin:8px 0 2px 0; text-align:center; }
    .status { display:inline-block; padding:4px 9px; margin:2px;
              border-radius:5px; font-size:12px; cursor:help; position:relative; }
    .status:hover::after { content:attr(data-tip); position:absolute; bottom:125%;
              left:50%; transform:translateX(-50%); width:220px; padding:10px;
              background:#111; color:white; border:1px solid #777; border-radius:6px;
              font-size:12px; line-height:1.5; text-align:left; white-space:normal;
              z-index:100; font-weight:normal; }
    .poison { background:#5a385e; color:#f5c6f7; }
    .stun { background:#6b4d20; color:#ffe29a; }
    .sleep { background:#304d6b; color:#c9e4ff; }
    .buff { background:#345641; color:#b6edc3; }
    .debuff { background:#623f53; color:#ffc7d9; }
    .move-grid { display:grid; grid-template-columns:repeat(2, minmax(0, 1fr)); gap:8px; }
    .move-grid .move-choice { width:auto; max-width:none; display:block; margin:0; min-height:78px; padding:7px 5px; }
    .move-grid .move-choice .btn { min-width:0; width:95%; white-space:normal; }
    .shop-item { text-align:left; background:#343451; border-radius:8px; padding:12px; margin:8px 0; }
    .shop-item .btn { margin-top:5px; }
    .inventory-row { display:flex; flex-wrap:wrap; justify-content:center; gap:7px; }
    .inventory-row .btn { margin:0; font-size:12px; }
    .item-panel { background:#252540; border-radius:10px; padding:6px 10px;
                  margin:8px auto; max-width:760px; text-align:center; }
    .battle-log-panel { max-width:760px; margin:5px auto; }
    h1, h2, h3 { text-align:center; }
  "))),
  tags$head(tags$style(HTML("
    #intro-overlay {
      position: fixed;
      inset: 0;
      background-color: #000000;
      display: flex;
      align-items: center;
      justify-content: center;
      z-index: 9999;
      animation: overlayFadeOut 1s ease-in-out 6.5s forwards;
    }

    #intro-content {
      max-width: 600px;
      padding: 0 30px;
      text-align: center;
      opacity: 0;
      animation: textFadeInOut 6.5s ease-in-out forwards;
    }

    @keyframes textFadeInOut {
      0%   { opacity: 0; }
      15%  { opacity: 1; }  /* Fades in over ~1s */
      80%  { opacity: 1; }  /* Stays readable for ~4.2s */
      100% { opacity: 0; }  /* Fades back to black */
    }

    @keyframes overlayFadeOut {
      0%   { opacity: 1; visibility: visible; }
      100% { opacity: 0; visibility: hidden; pointer-events: none; }
    }
  "))),
  div(id = "intro-overlay",
      div(id = "intro-content",
          p(style = "font-size:50px; color:#ffca28; margin-bottom:18px;", "Hero Quest"),
          p(style = "font-size:24px; line-height:1.7; color:#e0e2f0;", story_intro)
      )),
  titlePanel("Hero Quest"),
  uiOutput("screen")
)

# ---------- SERVER ----------

server <- function(input, output, session) {
  rv <- reactiveValues(
    screen = "select", hero = NULL, hero_key = "", hp = 0,
    wave = NULL, enemy_idx = 1, enemy_hp = 0, enemy_max_hp = 0, enemy_attack = 0,
    xp = 0, xp_needed = 50, lvl_picks = 0, after_level = "battle",
    pending_enemy = FALSE, pending_end_round = FALSE,
    log = character(), turn = 0, wave_turn = 0, coins = 0,
    inventory = c(healing = 0, strength = 0, shield = 0, antidote = 0),
    combat_xp = 0, combat_xp_cap = 0,
    atk_mod = 0, int_mod = 0, def_mod = 0, spd_mod = 0,
    enemy_atk_mod = 0, enemy_pdef_mod = 0, enemy_mdef_mod = 0, enemy_spd_mod = 0,
    poisoned = FALSE, stunned = FALSE, stun_turns = 0, sleep = FALSE,
    enemy_poisoned = FALSE, enemy_stunned = FALSE, enemy_stun_turns = 0, enemy_sleep = FALSE,
    guard = FALSE, guard_bonus = FALSE, smoke_bonus = FALSE,
    agility_turns = 0, chill_turns = 0, roar_bonus = FALSE,
    strength_turns = 0, shield_hits = 0, enrage = FALSE
  )
  
  calc_fraction <- function(modifier){
    if (modifier == 0){
      return(1)
    }
    else if (modifier < 0){
      return (2/(2 + abs(modifier)))
    }
    else{
      return ((2 + modifier)/2)
    }
  }
  
  apply_stat_move <- function(id, user_name, enemy_name) {
    spec <- switch(id,
                   power_boost    = list(stat = "int_mod", delta = 1, target = "hero", label = "intellect"),
                   agility        = list(stat = "spd_mod", delta = 1, target = "hero", label = "speed"),
                   bloodlust_roar = list(stat = "enemy_atk_mod", delta = -1, target = "enemy", label = "attack"),
                   acid_spit      = list(stat = "def_mod", delta = -1, target = "hero", label = "defense"),
                   cowards_ret    = list(stat = "enemy_spd_mod", delta = 1, target = "enemy", label = "speed"),
                   ash_cloud      = list(stat = "enemy_spd_mod", delta = 4, target = "enemy", label = "speed"),
                   harden         = list(stat = "enemy_pdef_mod", delta = 2, target = "enemy", label = "physical defense"),
                   NULL)
    if (is.null(spec)) return(invisible())
    
    who <- if (spec$target == "enemy") enemy_name else user_name
    rv[[spec$stat]] <- max(-4, min(4, rv[[spec$stat]] + spec$delta))
    if (spec$delta > 0) {
      add_log(who, "'s ", spec$label, " rose!")
    } else {
      add_log(who, "'s ", spec$label, " fell!")
    }
  }
  
  apply_heal <- function(id, user_name, max_hp, damage_dealt){
    spec <- switch(id,
                   cowards_ret    = list(num = 5, target = "enemy_hp", percentage = FALSE),
                   dark_siphon    = list(num = damage_dealt, target = "enemy_hp", percentage = FALSE),
                   NULL)
    if (is.null(spec)) return(invisible())
    if (spec$percentage){
      healed <- rv[[spec$target]]*spec$num
      rv[[spec$target]] <- min(max_hp, rv[[spec$target]]*(1 + spec$num))
      add_log(user_name, " recovered ", healed, " HP!")
    }
    else{
      old_hp <- rv[[spec$target]]
      rv[[spec$target]] <- min(max_hp, rv[[spec$target]] + spec$num)
      add_log(user_name, " recovered ", rv[[spec$target]] - old_hp, " HP!")
    }
  }
  
  clear_statuses <- function(keep_hpoison = FALSE) {
    rv$stunned <- FALSE; rv$stun_turns <- 0; rv$sleep <- FALSE
    if (!keep_hpoison) rv$poisoned <- FALSE
    rv$enemy_stunned <- FALSE; rv$enemy_stun_turns <- 0
    rv$enemy_sleep <- FALSE; rv$enemy_poisoned <- FALSE
  }
  
  reset_buffs <- function() {
    rv$atk_mod <- 0; rv$int_mod <- 0; rv$def_mod <- 0; rv$spd_mod <- 0
    rv$enemy_atk_mod <- 0; rv$enemy_pdef_mod <- 0
    rv$enemy_mdef_mod <- 0; rv$enemy_spd_mod <- 0
    rv$guard <- FALSE; rv$guard_bonus <- FALSE; rv$smoke_bonus <- FALSE
    rv$agility_turns <- 0; rv$chill_turns <- 0; rv$roar_bonus <- FALSE
    rv$strength_turns <- 0; rv$shield_hits <- 0; rv$enrage <- FALSE
  }
  
  add_log <- function(...) {
    rv$log <- c(rv$log, paste0(...))
  }
  
  load_hero <- function(key) {
    rv$hero_key <- key
    rv$hero <- hero_template[[key]]
    rv$hp   <- hero_template[[key]]$hp
  }
  
  start_game <- function(key) {
    req(key)
    load_hero(key)
    rv$xp <- 0; rv$xp_needed <- 50; rv$lvl_picks <- 0
    rv$coins <- 0
    rv$inventory <- c(healing = 0, strength = 0, shield = 0, antidote = 0)
    clear_statuses(); reset_buffs()
    #first is always a Slime or Goblin; later varies
    first <- enemies_template[sample(1:2, 1), ]
    #tougher enemies can appear from Battle 3 onward.
    second <- enemies_template[sample(1:4, 1), ]
    #berserker fights Wraith before the Dragon.
    if (key == "berserker") {
      others <- enemies_template[sample(nrow(enemies_template), 2, replace = TRUE), ]
      wraith <- enemies_template[enemies_template$name == "Wraith", ]
      rv$wave <- rbind(first, second, others, wraith, boss)
    } else {
      others <- enemies_template[sample(nrow(enemies_template), 3, replace = TRUE), ]
      rv$wave <- rbind(first, second, others, boss)
    }
    rownames(rv$wave) <- NULL
    rv$enemy_idx <- 1; rv$turn <- 0
    rv$log <- character()
    rv$pending_enemy <- FALSE; rv$pending_end_round <- FALSE
    load_enemy()
    add_log("The quest begins! A wild ", rv$wave$name[1], " appears!")
    rv$screen <- "battle"
  }
  
  load_enemy <- function() {
    enemy <- rv$wave[rv$enemy_idx, ]
    stage <- rv$enemy_idx
    hp_scale <- c(0.8, 0.95, 1.15, 1.30, 1.40, 1)[stage]
    attack_scale <- c(0.9, 1, 1.05, 1.15, 1.20, 1)[stage]
    rv$enemy_max_hp <- round(enemy$hp * hp_scale)
    rv$enemy_hp <- rv$enemy_max_hp
    rv$enemy_attack <- max(1, round(enemy$attack * attack_scale))
    rv$wave_turn <- 0
    rv$combat_xp <- 0
    rv$combat_xp_cap <- if (stage == 6) 0 else min(15, floor(enemy$xp / 2))
    clear_statuses(keep_hpoison = TRUE)
    reset_buffs()
  }
  
  gain_xp <- function(amount) {
    if (amount <= 0) return(invisible())
    rv$xp <- rv$xp + amount
    add_log("Gained ", amount, " XP!")
  }
  
  award_combat_xp <- function() {
    remaining <- rv$combat_xp_cap - rv$combat_xp
    amount <- min(3, remaining)
    if (amount > 0) {
      rv$combat_xp <- rv$combat_xp + amount
      gain_xp(amount)
    }
  }
  
  check_level <- function(destination) {
    if (rv$xp < rv$xp_needed) return(FALSE)
    rv$xp <- rv$xp - rv$xp_needed
    rv$hero$level <- rv$hero$level + 1
    rv$xp_needed <- calc_xp_needed(rv$hero$level)
    rv$lvl_picks <- 2
    rv$after_level <- destination
    rv$screen <- "level_up"
    add_log(rv$hero$name, " reached Level ", rv$hero$level, "!")
    TRUE
  }
  
  apply_level_up <- function(stat) {
    if (rv$screen != "level_up" || rv$lvl_picks <= 0) return(invisible())
    if (stat == "hp") {
      rv$hero$hp <- rv$hero$hp + 15
      rv$hp <- rv$hp + 15
      add_log("Max HP increased by 15!")
    } else {
      rv$hero[[stat]] <- rv$hero[[stat]] + 2
      add_log(tools::toTitleCase(stat), " increased by 2!")
    }
    rv$lvl_picks <- rv$lvl_picks - 1
    if (rv$lvl_picks > 0) return(invisible())
    if (check_level(rv$after_level)) return(invisible())
    rv$screen <- rv$after_level
    if (rv$screen == "battle" && rv$pending_end_round) resume_round()
  }
  
  apply_condition <- function(type, target, target_name) {
    base <- switch(type,
                   condition_st = "stunned",
                   condition_sl = "sleep",
                   condition_p  = "poisoned",
                   NULL)
    if (is.null(base)) return(invisible())
    flag <- if (target == "enemy") paste0("enemy_", base) else base
    rv[[flag]] <- TRUE
    if (base == "stunned") {
      turns <- if (target == "enemy") "enemy_stun_turns" else "stun_turns"
      rv[[turns]] <- 2
    }
    msg <- switch(base,
                  stunned  = " is stunned!",
                  sleep    = " falls asleep!",
                  poisoned = " is poisoned!")
    add_log(target_name, msg)
  }
  
  player_turn <- function(action) {
    enemy <- rv$wave[rv$enemy_idx, ]
    hero <- rv$hero
    if (rv$sleep) {
      if (runif(1) < 0.3) {
        rv$sleep <- FALSE
        add_log(hero$name, " wakes up!")
      } else {
        add_log(hero$name, " is asleep and misses the turn.")
        return(invisible())
      }
    }
    if (rv$stunned) {
      rv$stun_turns <- rv$stun_turns - 1
      if (rv$stun_turns <= 0) rv$stunned <- FALSE
      if (runif(1) < 0.3) {
        add_log(hero$name, " is stunned and cannot move.")
        return(invisible())
      }
    }
    
    if (startsWith(action, "item_")) {
      id <- sub("item_", "", action, fixed = TRUE)
      if (rv$inventory[id] <= 0) return(invisible())
      rv$inventory[id] <- rv$inventory[id] - 1
      if (id == "healing") {
        old <- rv$hp
        rv$hp <- min(hero$hp, rv$hp + 30)
        add_log("Healing Potion restored ", rv$hp - old, " HP.")
      } else if (id == "strength") {
        rv$strength_turns <- 3
        add_log("Strength Potion: 3 powered-up attacks ready!")
      } else if (id == "shield") {
        rv$shield_hits <- 2
        add_log("Shield Potion: 2 protected hits ready!")
      } else if (id == "antidote") {
        rv$poisoned <- FALSE; rv$stunned <- FALSE; rv$stun_turns <- 0; rv$sleep <- FALSE
        add_log("Antidote removed poison, stun and sleep!")
      }
      return(invisible())
    }
    
    if (action == "guard") {
      rv$guard <- TRUE; rv$guard_bonus <- TRUE
      add_log(hero$name, " guards and prepares a stronger Slash!")
      return(invisible())
    }
    if (action == "smoke_bomb") {
      rv$guard <- TRUE; rv$smoke_bonus <- TRUE
      add_log(hero$name, " hides in smoke! The next hit is reduced and Backstab is empowered.")
      return(invisible())
    }
    if (action == "power_boost") {
      apply_stat_move(action, hero$name, enemy$name)
      return(invisible())
    }
    if (action == "agility") {
      apply_stat_move(action, hero$name, enemy$name)
      rv$agility_turns <- 3
      add_log(hero$name, " is agile! Increased dodge chance for 3 enemy attacks.")
      return(invisible())
    }
    if (action == "bloodlust_roar") {
      apply_stat_move(action, hero$name, enemy$name)
      rv$roar_bonus <- TRUE
      add_log(hero$name, " roars! Enemy Attack fell; the next strike is empowered.")
      return(invisible())
    }
    if (action == "sleep_fog") {
      if (enemy$name == "Ember Dragon" && runif(1) < 0.40) {
        add_log("The Ember Dragon resisted Sleep Fog!")
      } else {
        apply_condition("condition_sl", "enemy", enemy$name)
      }
      return(invisible())
    }
    
    move <- moves[moves$owner == rv$hero_key & moves$id == action, ]
    if (nrow(move) != 1) return(invisible())
    if (action %in% c("spear_throw", "reckless_strike") && runif(1) < 0.25) {
      add_log(hero$name, " missed with ", move$label, "!")
      return(invisible())
    }
    enemy_speed <- enemy$speed * calc_fraction(rv$enemy_spd_mod)
    if (runif(1) < enemy_speed / 100) {
      add_log(enemy$name, " dodged ", move$label, "!")
      return(invisible())
    }
    
    crit_chance <- if (action == "backstab") 0.35 else 0.20
    crit <- runif(1) < crit_chance
    mult <- if (crit) 1.5 else 1
    if (rv$strength_turns > 0) {
      mult <- mult * 1.25
      rv$strength_turns <- rv$strength_turns - 1
    }
    if (action == "slash" && rv$guard_bonus) {
      mult <- mult * 1.6
      rv$guard_bonus <- FALSE
    }
    if (action == "backstab" && rv$smoke_bonus) {
      mult <- mult * 1.7
      rv$smoke_bonus <- FALSE
    }
    if (rv$roar_bonus) {
      #frenzy chop benefits most from setting up bloodlust roar
      mult <- mult * if (action == "frenzy_chop") 1.8 else 1.5
      rv$roar_bonus <- FALSE
    }
    is_magic <- move$type == "magic"
    attack <- if (is_magic) hero$intellect * (1 + 0.25 * rv$int_mod) else
      hero$attack * calc_fraction(rv$atk_mod)
    defense <- if (is_magic) enemy$mag_defense * calc_fraction(rv$enemy_mdef_mod) else
      enemy$phys_defense * calc_fraction(rv$enemy_pdef_mod)
    damage <- calc_damage(attack, defense, mult, move$power)
    damage <- min(damage, rv$enemy_hp)
    rv$enemy_hp <- rv$enemy_hp - damage
    add_log(hero$name, " uses ", move$label, " for ", damage, " damage.")
    if (crit) add_log("Critical hit!")
    award_combat_xp()
    
    if (action == "shield_bash" && rv$enemy_hp > 0 && runif(1) < 0.60)
      apply_condition("condition_st", "enemy", enemy$name)
    if (action == "ice_shard" && rv$enemy_hp > 0) {
      rv$chill_turns <- 2
      if (runif(1) < 0.30) rv$enemy_spd_mod <- max(-4, rv$enemy_spd_mod - 1)
      add_log(enemy$name, " is chilled: weaker attacks for 2 attempts!")
    }
    if (action == "shadow_bolt" && rv$enemy_hp > 0) {
      rv$enemy_pdef_mod <- max(-4, rv$enemy_pdef_mod - 2)
      add_log(enemy$name, "'s Physical Defense fell!")
    }
    if (action == "reckless_strike") {
      rv$hp <- max(0, rv$hp - 4)
      add_log(hero$name, " takes 4 recoil damage!")
      if (rv$hp <= 0) rv$screen <- "defeat"
    }
  }
  
  enemy_turn <- function() {
    enemy <- rv$wave[rv$enemy_idx, ]
    if (rv$enemy_sleep) {
      wake_chance <- if (enemy$name == "Ember Dragon") 0.55 else 0.30
      if (runif(1) < wake_chance) {
        rv$enemy_sleep <- FALSE
        add_log(enemy$name, " wakes up!")
      } else {
        add_log(enemy$name, " is fast asleep.")
        return(invisible())
      }
    }
    if (rv$enemy_stunned) {
      rv$enemy_stun_turns <- rv$enemy_stun_turns - 1
      if (rv$enemy_stun_turns <= 0) rv$enemy_stunned <- FALSE
      if (runif(1) < 0.30) {
        add_log(enemy$name, " is stunned and misses its action.")
        return(invisible())
      }
    }
    if (enemy$name == "Ember Dragon" && rv$enemy_hp <= 60 && !rv$enrage) {
      rv$enrage <- TRUE
      rv$enemy_pdef_mod <- max(-4, rv$enemy_pdef_mod - 2)
      rv$enemy_mdef_mod <- max(-4, rv$enemy_mdef_mod - 2)
      add_log("The Ember Dragon becomes enraged! Higher Attack, but lower defenses!")
    }
    enemy_moves <- get_moves(enemy$name)
    move <- enemy_moves[sample(nrow(enemy_moves), 1), ]
    types <- strsplit(move$type, "+", fixed = TRUE)[[1]]
    damage <- 0
    if ("physical" %in% types) {
      dodge <- rv$hero$speed * calc_fraction(rv$spd_mod) / 100
      if (rv$agility_turns > 0) {
        dodge <- dodge + 0.35
        rv$agility_turns <- rv$agility_turns - 1
      }
      if (runif(1) < min(0.75, dodge)) {
        add_log(rv$hero$name, " dodged ", move$label, "!")
        return(invisible())
      }
      attack <- rv$enemy_attack * calc_fraction(rv$enemy_atk_mod)
      if (rv$enrage) attack <- attack * 1.5
      if (rv$chill_turns > 0) {
        attack <- attack * 0.7
        rv$chill_turns <- rv$chill_turns - 1
      }
      defense <- rv$hero$defense * calc_fraction(rv$def_mod)
      mult <- if (runif(1) < 0.20) 1.5 else 1
      damage <- calc_damage(attack, defense, mult, move$power)
      if (rv$guard) {
        damage <- max(1, round(damage / 2))
        rv$guard <- FALSE
      }
      if (rv$shield_hits > 0) {
        damage <- max(1, round(damage / 2))
        rv$shield_hits <- rv$shield_hits - 1
      }
      rv$hp <- max(0, rv$hp - damage)
      add_log(enemy$name, " uses ", move$label, " for ", damage, " damage.")
      if (rv$hp <= 0) {
        rv$screen <- "defeat"
        return(invisible())
      }
    }
    if ("stat" %in% types) {
      apply_stat_move(move$id, rv$hero$name, enemy$name)
    }
    if ("heal" %in% types) {
      apply_heal(move$id, enemy$name, rv$enemy_max_hp, damage)
    }
    if ("condition_p" %in% types) apply_condition("condition_p", "hero", rv$hero$name)
    if ("condition_st" %in% types) apply_condition("condition_st", "hero", rv$hero$name)
  }
  
  apply_poison <- function() {
    if (rv$poisoned) {
      if (runif(1) < 0.20) {
        rv$poisoned <- FALSE
        add_log(rv$hero$name, " recovers from poison!")
      } else {
        damage <- max(1, floor(rv$hp / 8))
        rv$hp <- max(0, rv$hp - damage)
        add_log(rv$hero$name, " takes ", damage, " poison damage.")
      }
    }
    if (rv$enemy_poisoned) {
      if (runif(1) < 0.20) rv$enemy_poisoned <- FALSE else
        rv$enemy_hp <- max(0, rv$enemy_hp - max(1, floor(rv$enemy_hp / 8)))
    }
    if (rv$hp <= 0) rv$screen <- "defeat"
  }
  
  finish_wave <- function() {
    enemy <- rv$wave[rv$enemy_idx, ]
    add_log(enemy$name, " is defeated!")
    if (rv$enemy_idx == nrow(rv$wave)) {
      rv$screen <- "victory"
      return(invisible())
    }
    # Fixed victory XP plus combat XP rewards longer battles slightly.
    remaining_xp <- round(enemy$xp * 0.85)
    gain_xp(remaining_xp)
    # Faster victories still earn more coins, but the bonus is smaller.
    coins_earned <- 10 + 4 * rv$enemy_idx + max(0, 6 - rv$wave_turn)
    rv$coins <- rv$coins + coins_earned
    add_log("Victory bonus: ", coins_earned, " coins! Balance: ", rv$coins)
    rv$pending_end_round <- FALSE; rv$pending_enemy <- FALSE
    if (!check_level("shop")) rv$screen <- "shop"
  }
  
  resume_round <- function() {
    if (rv$screen != "battle" || !rv$pending_end_round) return(invisible())
    if (rv$pending_enemy) {
      enemy_turn()
      rv$pending_enemy <- FALSE
    }
    if (rv$screen == "defeat") {
      rv$pending_end_round <- FALSE
      return(invisible())
    }
    if (rv$enemy_hp <= 0) {
      finish_wave()
      return(invisible())
    }
    apply_poison()
    rv$pending_end_round <- FALSE
    if (rv$screen == "defeat") return(invisible())
    if (rv$enemy_hp <= 0) finish_wave()
  }
  
  play_round <- function(action) {
    if (rv$screen != "battle") return(invisible())
    if (!startsWith(action, "item_") &&
        !(action %in% get_moves(rv$hero_key)$id)) return(invisible())
    if (startsWith(action, "item_")) {
      id <- sub("item_", "", action, fixed = TRUE)
      if (!(id %in% names(rv$inventory)) || rv$inventory[id] <= 0) return(invisible())
    }
    rv$turn <- rv$turn + 1
    rv$wave_turn <- rv$wave_turn + 1
    add_log("Turn ", rv$turn, " (battle round ", rv$wave_turn, ")")
    # Guard remains active until the next enemy hit.
    enemy <- rv$wave[rv$enemy_idx, ]
    enemy_speed <- enemy$speed * calc_fraction(rv$enemy_spd_mod)
    hero_speed <- rv$hero$speed * calc_fraction(rv$spd_mod)
    enemy_first <- enemy_speed > hero_speed
    if (enemy_first) enemy_turn()
    if (rv$screen == "defeat") return(invisible())
    player_turn(action)
    if (rv$screen == "defeat") return(invisible())
    if (rv$enemy_hp <= 0) {
      finish_wave()
      return(invisible())
    }
    # A mid-fight level-up pauses before the enemy's remaining turn.
    rv$pending_enemy <- !enemy_first
    rv$pending_end_round <- TRUE
    if (check_level("battle")) return(invisible())
    resume_round()
  }
  
  next_wave <- function() {
    if (rv$screen != "shop") return(invisible())
    heal <- round(0.4 * rv$hero$hp)
    old_hp <- rv$hp
    rv$hp <- min(rv$hero$hp, rv$hp + heal)
    rv$enemy_idx <- rv$enemy_idx + 1
    load_enemy()
    add_log("You rest and recover ", rv$hp - old_hp,
            " HP. Next enemy: ", rv$wave$name[rv$enemy_idx], "!")
    rv$screen <- "battle"
  }
  
  buy_item <- function(id) {
    if (rv$screen != "shop") return(invisible())
    item <- items[items$id == id, ]
    if (nrow(item) != 1 || rv$coins < item$price ||
        rv$inventory[id] >= item$limit) return(invisible())
    rv$coins <- rv$coins - item$price
    rv$inventory[id] <- rv$inventory[id] + 1
    add_log("Purchased ", item$name, " for ", item$price, " coins.")
  }
  
  observeEvent(input$start, start_game(input$hero_pick))
  lapply(moves$id[moves$owner %in% names(hero_template)], function(mid) {
    observeEvent(input[[paste0("move_", mid)]], play_round(mid), ignoreInit = TRUE)
  })
  lapply(items$id, function(id) {
    observeEvent(input[[paste0("buy_", id)]], buy_item(id), ignoreInit = TRUE)
    observeEvent(input[[paste0("item_", id)]], play_round(paste0("item_", id)), ignoreInit = TRUE)
  })
  lapply(c("hp", "attack", "intellect", "defense", "speed"), function(stat) {
    observeEvent(input[[paste0("lvl_", stat)]], apply_level_up(stat), ignoreInit = TRUE)
  })
  observeEvent(input$leave_shop, next_wave())
  observeEvent(input$restart, rv$screen <- "select")

  
# Run stats summary/graph
  output$run_stats <- renderUI({
    req(rv$hero)
    hits       <- get_hits(rv$log, rv$hero$name)
    my_hits    <- filter(hits, hero_attacked)
    enemy_hits <- filter(hits, !hero_attacked)
    my_crits    <- sum(my_hits$crit)
    enemy_crits <- sum(enemy_hits$crit)

    div(style = "margin: 15px auto; max-width: 560px;",
        h3("Run Summary"),
        div(class = "stat-item", "Turns: ", rv$turn),
        div(class = "stat-item", "Damage dealt: ", sum(my_hits$damage),
            " | Damage taken: ", sum(enemy_hits$damage)),
        div(class = "stat-item", "Your crits: ", my_crits, " of ", nrow(my_hits),
            " hits (coded chance: 20%)", br(), em(luck_message(my_crits, nrow(my_hits)))),
        div(class = "stat-item", "Enemy crits: ", enemy_crits, " of ", nrow(enemy_hits),
            " hits (coded chance: 20%)"),
        p(style = "font-size:12px; color:#aaa;",
          "Damage counts direct hits only (poison isn't logged with a number).")
    )
  })

  output$run_plot <- renderPlot({
    req(rv$hero)
    hits <- get_hits(rv$log, rv$hero$name)
    req(nrow(hits) > 0)

    hits <- hits %>%
      mutate(who = if_else(hero_attacked, "Dealt", "Taken")) %>%
      group_by(who) %>%
      mutate(total = cumsum(damage))  # running total of damage for each side

    ggplot(hits, aes(x = turn, y = total, colour = who)) +
      geom_step(linewidth = 1.2) +
      scale_colour_manual(values = c(Dealt = "#4caf50", Taken = "#e53935")) +
      labs(title = "Damage over the run", x = "Turn", y = "Total damage so far", colour = NULL) +
      theme_minimal(base_size = 14) +
      theme(plot.background = element_rect(fill = "#2b2b4a", colour = NA),
            text = element_text(colour = "white"))
  }, bg = "#2b2b4a")

  
  # --- Screens ---
  output$hero_preview <- renderUI({
    h <- hero_template[[input$hero_pick]]
    req(h)
    div(class = "card",
        h3(h$name), p(style = "margin: 10px 8px 16px 8px;", em(h$blurb)),
        fluidRow(
          column(6, div(class = "stat-item", "HP: ", h$hp)),
          column(6, div(class = "stat-item", "Attack: ", h$attack)),
          column(6, div(class = "stat-item", "Defense: ", h$defense)),
          column(6, div(class = "stat-item", "Intellect: ", h$intellect)),
          column(12, div(class = "stat-item", "Speed: ", h$speed))
        ))
  })
  
  output$move_buttons <- renderUI({
    m <- get_moves(rv$hero_key)
    div(class = "move-grid", lapply(seq_len(nrow(m)), function(i) {
      div(class = "move-choice",
          actionButton(paste0("move_", m$id[i]), m$label[i], class = "btn-move btn-primary"),
          div(class = "move-desc", move_descriptions[m$id[i]]))
    }))
  })
  
  output$item_buttons <- renderUI({
    # Compact inventory buttons. Hover for the item description.
    div(class = "inventory-row", lapply(seq_len(nrow(items)), function(i) {
      id <- items$id[i]
      actionButton(paste0("item_", id),
                   paste0(items$name[i], " (", rv$inventory[id], ")"),
                   class = "btn-info", title = items$description[i],
                   disabled = if (rv$inventory[id] == 0) "disabled" else NULL)
    }))
  })
  
  output$screen <- renderUI({
    if (rv$screen == "select") {
      return(tagList(
        h2("Choose your hero"),
        p(style = "text-align:center; color:#bbbdd1;", "Pick a class to begin your quest."),
        div(class = "hero-select",
            selectInput("hero_pick", "List of heroes:",
                        choices = names(hero_template)),
            uiOutput("hero_preview"),
            actionButton("start", "Start quest", class = "btn-primary btn-lg")
        )
      ))
    }
    
    if (rv$screen == "level_up") {
      hero <- rv$hero
      return(div(class = "card",
                 h2("Level Up! The goddess blesses you with upgrades."),
                 p(hero$name, " reached ", strong("Level ", hero$level), "!"),
                 p("Current Stats — HP: ", hero$hp, " | ATK: ", hero$attack,
                   " | INT: ", hero$intellect, " | DEF: ", hero$defense,
                   " | SPD: ", hero$speed),
                 p(class = "level-info", "Pick your upgrades (", strong(rv$lvl_picks), " left)."),
                 p(class = "level-info", "HP = health | Attack = physical | Intellect = magic | Defense = protection | Speed = dodge"),
                 div(style = "margin-top: 15px;",
                     actionButton("lvl_hp",        "+15 Max HP",   class = "btn-move btn-success"),
                     actionButton("lvl_attack",    "+2 Attack",    class = "btn-move btn-danger"),
                     actionButton("lvl_intellect", "+2 Intellect", class = "btn-move btn-primary"),
                     actionButton("lvl_defense",   "+2 Defense",   class = "btn-move btn-warning"),
                     actionButton("lvl_speed",     "+2 Speed",     class = "btn-move btn-info")
                 )
      ))
    }
    
    if (rv$screen == "shop") {
      return(div(class = "card", h2("Traveling Merchant"),
                 p("You defeated ", rv$wave$name[rv$enemy_idx], "."),
                 h3("Coins: ", rv$coins),
                 p("Buy supplies for your next battle. Each item uses one combat turn."),
                 p("Healing Potion: max 2 | Antidote: max 2 | Other items: max 3"),
                 fluidRow(lapply(seq_len(nrow(items)), function(i) {
                   id <- items$id[i]
                   column(6, div(class = "shop-item",
                                 h4(items$name[i], " — ", items$price[i], " coins"),
                                 p(items$description[i]),
                                 p("Owned: ", rv$inventory[id], " / ", items$limit[i]),
                                 if (rv$coins < items$price[i] || rv$inventory[id] >= items$limit[i]) {
                                   actionButton(paste0("buy_", id), "Buy", class = "btn-success", disabled = "disabled")
                                 } else {
                                   actionButton(paste0("buy_", id), "Buy", class = "btn-success")
                                 }))
                 })),
                 actionButton("leave_shop", "Continue quest", class = "btn-primary btn-lg")))
    }
    if (rv$screen == "victory") {
      return(div(class = "card",
                 h2("Victory!"),
                 p("The ", strong(rv$wave$name[nrow(rv$wave)]), " has fallen."),
                 p("Congralutaions, fellow hero. This world is freed from the tyranny of the Ember Dragon. The Queen and Princess has awakened and has fallen in love with you.
                   She casts her loving spell sending you back to Professor Spark's office in Boelter Hall."),
                 p("As Professor Sparks scores an A+ on your final, he sees you and the queen and the princess holding hands. He faints."),
                 h3("Thanks for playing!"),
                 uiOutput("run_stats"),                     
                 plotOutput("run_plot", height = "280px"),
                 actionButton("restart", "Play again", class = "btn-success")
      ))
    }
    
    if (rv$screen == "defeat") {
      return(div(class = "card",
                 h2("Defeated..."),
                 p("Sorry. You lost. Fortunately, the graceful goddess revived your soul. She shouted from the sky:"),
                 p("“Insufficient sample size. Run the trial again.”"),
                 uiOutput("run_stats"),
                 plotOutput("run_plot", height = "280px"),
                 actionButton("restart", "Try again", class = "btn-danger")
      ))
    }
    
    # Battle screen
    hero  <- rv$hero
    enemy <- rv$wave[rv$enemy_idx, ]
    fluidRow(
      column(6, div(class = "card",
                    h3(hero$name, " (Lv. ", hero$level, ")"),
                    hp_bar(rv$hp, hero$hp, "#4caf50", " HP"),
                    hp_bar(rv$xp, rv$xp_needed, "#3f51b5", " XP"),
                    p("Coins: ", strong(rv$coins)),
                    div(class = "status-row",
                        if (rv$poisoned) tags$span(class = "status poison", `data-tip` = "Poison damage is based on current HP and may occur after each round.", "Poisoned"),
                        if (rv$stunned) tags$span(class = "status stun", `data-tip` = "30% chance to lose your action when you try to move.", paste("Stunned:", rv$stun_turns)),
                        if (rv$sleep) tags$span(class = "status sleep", `data-tip` = "30% chance to wake up when you try to act; otherwise you cannot move.", "Asleep"),
                        stat_badges(
                          c(ATK = rv$atk_mod, INT = rv$int_mod, DEF = rv$def_mod, SPD = rv$spd_mod),
                          c("Affects physical attacks.", "Affects magic attacks.",
                            "Affects damage taken.", "Affects attack order and dodging.")
                        ),
                        if (rv$guard_bonus) tags$span(class = "status buff", "Guard: next Slash boosted"),
                        if (rv$smoke_bonus) tags$span(class = "status buff", "Smoke: next Backstab boosted"),
                        if (rv$agility_turns > 0) tags$span(class = "status buff", paste("Agility:", rv$agility_turns)),
                        if (rv$roar_bonus) tags$span(class = "status buff", "Roar: next attack boosted"),
                        if (rv$strength_turns > 0) tags$span(class = "status buff", paste("Strength:", rv$strength_turns)),
                        if (rv$shield_hits > 0) tags$span(class = "status buff", paste("Shield:", rv$shield_hits))
                    )
      )),
      column(6, div(class = "card",
                    h3(enemy$name),
                    hp_bar(rv$enemy_hp, rv$enemy_max_hp, "#e53935", " HP"),
                    div(class = "status-row",
                        if (rv$enemy_poisoned) tags$span(class = "status poison", `data-tip` = "Poison damage is based on current HP and may occur after each round.", "Poisoned"),
                        if (rv$enemy_stunned) tags$span(class = "status stun", `data-tip` = "30% chance to lose an action when trying to move.", paste("Stunned:", rv$enemy_stun_turns)),
                        if (rv$enemy_sleep) tags$span(class = "status sleep", `data-tip` = "30% chance to wake up when trying to act; otherwise cannot move.", "Asleep"),
                        stat_badges(
                          c(ATK = rv$enemy_atk_mod, PDEF = rv$enemy_pdef_mod,
                            MDEF = rv$enemy_mdef_mod, SPD = rv$enemy_spd_mod),
                          c("Affects physical attacks.", "Affects physical damage taken.",
                            "Affects magic damage taken.", "Affects attack order and dodging.")
                        ),
                        if (rv$chill_turns > 0) tags$span(class = "status debuff", paste("Chilled:", rv$chill_turns)),
                        if (rv$enrage) tags$span(class = "status stun", "Enraged")
                    ),
                    p("Enemy ", rv$enemy_idx, " of ", nrow(rv$wave))
      )),
      column(12, div(class = "action-panel", style = "text-align:center;",
                     h4("Choose your action"),
                     uiOutput("move_buttons")
      )),
      column(12, div(class = "item-panel",
                     h5("Items (using an item costs a turn)"), uiOutput("item_buttons"))),
      column(12, h4("Battle log", tags$small(style = "color:#aaa9c0; font-size:12px; margin-left:10px;", "Recent events (oldest first)")),
             div(class = "log", lapply(tail(rv$log, 14), function(m) {
               colour <- "#eee"
               if (grepl("Critical hit|stunned|asleep|poisoned", m)) colour <- "#ffca28"
               if (grepl("recovered|recover|rose|healed", m)) colour <- "#81c784"
               if (grepl("dodged|defeated", m)) colour <- "#90caf9"
               if (grepl("^Turn ", m)) colour <- "#9fa8da"
               div(style = paste0("color:", colour, ";"), m)
             })))
    )
  })
}

shinyApp(ui, server)
