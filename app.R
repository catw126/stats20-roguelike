library(shiny)
library(tidyverse)


# ---------- GAME DATA (edit these to tweak the game) ----------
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
  berserker = list(name = "Berserker", hp = 100, attack = 10, defense = 5, intellect = 2,
                   speed = 7, level = 1, blurb = "A ferocious combatant who fights for the thrill of the hunt.
                Utilizes intimidation and overwhelming physical power to shred through monsters.")
)

enemies_template <- data.frame( 
  name    = c("Slime", "Goblin", "Skeleton", "Cultist", "Stone Golem", "Wraith"), #maybe add a few more?
  hp      = c(40, 60, 60, 50, 70, 60),
  attack  = c(4, 6, 5, 6, 7, 6), #modify these to match the <= 10 base stats from above
  phys_defense = c(2, 2, 4, 1, 7, 15), #simulating wraith invis with just insanely high physical defense
  mag_defense = c(1, 2, 2, 5, 3, 7), 
  speed = c(3, 4, 5, 5, 2, 6),
  xp = c(30, 45, 60, 65, 80, 85),
  stringsAsFactors = FALSE
) 

boss <- data.frame(
  name = "Ember Dragon",
  hp = 120,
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
  "knight",       "spear_throw",    "Spear Throw",     "physical",               1.0,
  "mage",         "fireball",       "Fireball",        "magic",                  1.0,
  "mage",         "ice_shard",      "Ice Shard",       "magic",                  1.0,    
  "mage",         "power_boost",    "Power Boost",     "stat",                   0.0,
  "mage",         "sleep_fog",      "Sleep Fog",       "condition_sl",           0.0,
  "assassin",     "backstab",       "Backstab",        "physical",               1.0,
  "assassin",     "shadow_bolt",    "Shadow Bolt",     "magic",                  1.0,
  "assassin",     "agility",        "Agility",         "stat",                   0.0,
  "berserker",    "frenzy_chop",    "Frenzy Chop",     "physical",               1.0,
  "berserker",    "bloodlust_roar", "Bloodlust Roar",  "stat",                   0.0,
  "berserker",    "body_slam",      "Body Slam",       "physical",               1.2,
  "Slime",        "tackle",         "Tackle",          "physical",               1.0,
  "Slime",        "acid_spit",      "Acid Spit",       "physical+stat",          0.5,
  "Goblin",       "cowards_ret",    "Coward's Retreat","stat+heal",              0.0,
  "Goblin",       "rusty_shiv",     "Rusty Shiv",      "physical",               1.0,
  "Skeleton",     "bone_bash",      "Bone Bash",       "physical",               1.2,
  "Cultist",      "staff_strike",   "Staff Strike",    "physical",               0.5, #im simulating difference between physical and magical with this, easier than making 2 stats
  "Cultist",      "dark_siphon",    "Dark Siphon",     "physical+heal",          1.0,
  "Stone Golem",  "boulder_smash",  "Boulder Smash",   "physical",               1.5,
  "Stone Golem",  "harden",         "Harden",          "stat",                   0.0,     
  "Wraith",       "chilling_touch", "Chilling Touch",  "physical",               1.8, #higher number for ignore defense ig
  "Ember Dragon", "rending_claw",   "Rending Claw",    "physical+condition_p",   1.0,         
  "Ember Dragon", "scorching_br",   "Scorching Breath","physical",               1.3,
  "Ember Dragon", "tail_sweep",     "Tail Sweep",      "physical+condition_st",  1.0,
  "Ember Dragon", "ash_cloud",      "Ash Cloud",       "stat",                   0
)


move_descriptions <- c(
  slash = "Physical attack (1.0x power)",
  shield_bash = "Weaker attack + stun (0.7x power)",
  spear_throw = "Physical attack (1.0x power)",
  fireball = "Magic attack (1.0x power)",
  ice_shard = "Magic attack (1.0x power)",
  power_boost = "Raises your intellect",
  sleep_fog = "Puts the enemy to sleep",
  backstab = "Physical attack (1.0x power)",
  shadow_bolt = "Magic attack (1.0x power)",
  agility = "Raises your speed",
  frenzy_chop = "Physical attack (1.0x power)",
  bloodlust_roar = "Lowers enemy attack",
  body_slam = "Strong physical attack (1.2x power)"
)

story_intro <- paste(
  "Professor Sparks has caught you sleeping in class and banished your soul to the fantasy realm as part of a massive experiment in probability!",
  "Pick a hero, survive five randomized floors, and slay the Ember Dragon to return to the real world."
)

# ---------- HELPER FUNCTIONS (plain R, no Shiny needed) ----------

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
    screen = "select",   # "select", "battle", "victory", "defeat"
    hero = NULL, hero_key = "", hp = 0, guard = FALSE, wave = NULL,
    enemy_idx = 1, enemy_hp = 0,
    xp = 0, xp_needed = 50, lvl_picks = 0,
    log = character(), turn = 0,
    
    # --- DYNAMIC MODIFIERS & BUFFS (Temporary additions/multipliers) ---
    atk_mod = 0, #gonna treat these like stat stages, with each additional stage changing the multiplier 
    int_mod = 0, #probably should max out at +/- 4
    def_mod = 0,
    spd_mod = 0,
    
    enemy_atk_mod = 0,
    enemy_pdef_mod = 0,
    enemy_mdef_mod = 0,
    enemy_spd_mod = 0,
    
    # --- STATUS FLAGS ---
    poisoned = FALSE,
    stunned = FALSE,
    sleep = FALSE, #can add more status effects if we feel like it but this is base list
    
    enemy_poisoned = FALSE,
    enemy_stunned = FALSE,
    enemy_sleep = FALSE,
    
    enrage = FALSE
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
                   cowards_ret    = list(num = 10, target = "enemy_hp", percentage = FALSE),
                   dark_siphon    = list(num = damage_dealt, target = "enemy_hp", percentage = FALSE),
                   NULL)
    if (is.null(spec)) return(invisible())
    if (spec$percentage){
      healed <- rv[[spec$target]]*spec$num
      rv[[spec$target]] <- min(max_hp, rv[[spec$target]]*(1 + spec$num))
      add_log(user_name, " recovered ", healed, " HP!")
    }
    else{
      rv[[spec$target]] <- min(max_hp, rv[[spec$target]] + spec$num)
      add_log(user_name, " recovered ", spec$num, " HP!")
    }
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
    msg <- switch(base,
                  stunned  = " is stunned!",
                  sleep    = " falls asleep!",
                  poisoned = " is poisoned!")
    add_log(target_name, msg)
  }
  
  clear_statuses <- function(keep_hpoison = FALSE) {
    rv$stunned <- FALSE
    rv$sleep <- FALSE
    if (!keep_hpoison) rv$poisoned <- FALSE
    rv$enemy_stunned <- FALSE
    rv$enemy_sleep <- FALSE
    rv$enemy_poisoned <- FALSE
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
    load_hero(key)
    rv$guard <- FALSE
    rv$enrage <- FALSE
    rv$xp <- 0
    rv$xp_needed <- calc_xp_needed(1)
    rv$lvl_picks <- 0
    clear_statuses()
    grunts <- enemies_template[sample(nrow(enemies_template), 5, replace = TRUE), ]
    rv$wave <- rbind(grunts, boss)
    rownames(rv$wave) <- NULL
    rv$enemy_idx <- 1
    rv$enemy_hp <- rv$wave$hp[1]
    rv$atk_mod <- 0; rv$def_mod <- 0; rv$spd_mod <- 0; rv$int_mod <- 0;
    rv$enemy_atk_mod <- 0; rv$enemy_mdef_mod <- 0; rv$enemy_spd_mod <- 0; rv$enemy_pdef_mod <- 0;
    rv$log <- paste0("The quest begins! A wild ", rv$wave$name[1], " appears!")
    rv$turn <- 0
    rv$screen <- "battle"
  }
  
  player_turn <- function(action) {
    hero  <- rv$hero
    enemy <- rv$wave[rv$enemy_idx, ]
    move <- moves[moves$id == action, ]
    hero_atk <- hero$attack * calc_fraction(rv$atk_mod)
    hero_int <- hero$intellect * calc_fraction(rv$int_mod)
    enemy_pdef <- enemy$phys_defense * calc_fraction(rv$enemy_pdef_mod)
    enemy_mdef <- enemy$mag_defense * calc_fraction(rv$enemy_mdef_mod)
    enemy_spd <- enemy$speed*calc_fraction(rv$enemy_spd_mod)
    move_types <- strsplit(move$type, "+", fixed = TRUE)[[1]]
    d <- 0
    
    hero_mult <- if (runif(1, 0, 1) >= 0.80) 1.5 else 1 #Crit chance, do we want to put that in log text?
    crit <- if (hero_mult == 1.5) TRUE else FALSE
    
    if (rv$sleep) {
      if (runif(1) < 0.3) {
        rv$sleep <- FALSE
        add_log(hero$name, " wakes up!")
      } else {
        add_log(hero$name, " is fast asleep.")
        return(invisible())
      }
    }
    
    if (rv$stunned && runif(1, 0, 1) >= 0.70){
      add_log(hero$name, " is stunned and cannot move.")
      return(invisible())
    }
    if ("physical" %in% move_types) { #TODO: implement stat boost/lowering moves once those are finalized
      if (runif(1) < enemy_spd / 100) {
        add_log(enemy$name, " dodged ", hero$name, "'s ", move$label, "!")
        return(invisible())
      }
      d <- calc_damage(hero_atk, enemy_pdef, hero_mult, move$power)
      rv$enemy_hp <- max(0, rv$enemy_hp - d)     
      add_log(hero$name, " uses ", move$label, " on ", enemy$name, " for ", d, " damage.")
      if (crit) add_log("Critical hit! 50% attack boost!")
    } 
    else if ("magic" %in% move_types) { 
      if (runif(1) < enemy_spd / 100) {
        add_log(enemy$name, " dodged ", hero$name, "'s ", move$label, "!")
        return(invisible())
      }
      d <- calc_damage(hero_int, enemy_mdef, hero_mult, move$power)
      rv$enemy_hp <- max(0, rv$enemy_hp - d)
      add_log(hero$name, " uses ", move$label, " on ", enemy$name, " for ", d, " damage.")
      if (crit) add_log("Critical hit! 50% attack boost!")
    } 
    if (rv$enemy_hp <= 0) return(invisible())
    if ("stat" %in% move_types) {
      apply_stat_move(action, hero$name, enemy$name)
    }
    if (any(startsWith(move_types, "condition"))) {
      apply_condition(move_types[startsWith(move_types, "condition")], "enemy", enemy$name)
    }
    if ("heal" %in% move_types){
      apply_heal(action, hero$name, hero$hp, d)
    }
    
    if (rv$poisoned){
      if (runif(1) < 0.2) {
        rv$poisoned <- FALSE
        add_log(hero$name, " recovers from poison!")
      }
      else{
        rv$hp <- rv$hp - floor(rv$hp * (1/8))
        add_log(hero$name, " takes poison damage.")
      }
    }
    if (rv$enemy_poisoned){
      if (runif(1) < 0.2) {
        rv$enemy_poisoned <- FALSE
        add_log(enemy$name, " recovers from poison!")
      }
      else{
        rv$enemy_hp <- rv$enemy_hp - floor(rv$enemy_hp * (1/8))
        add_log(enemy$name, " takes poison damage.")
      }
    }
    if (rv$hp <= 0) rv$screen <- "defeat"
  }
  
  enemy_turn <- function() {
    hero  <- rv$hero
    enemy <- rv$wave[rv$enemy_idx, ]
    enemy_moves <- get_moves(enemy$name)
    enemy_move <- enemy_moves[sample(nrow(enemy_moves), 1), ]
    enemy_atk <- enemy$attack*calc_fraction(rv$enemy_atk_mod)
    hero_def <- hero$defense*calc_fraction(rv$def_mod)
    hero_spd <- hero$speed*calc_fraction(rv$spd_mod)
    move_types <- strsplit(enemy_move$type, "+", fixed = TRUE)[[1]]
    d <- 0
    
    enemy_mult <- if (runif(1, 0, 1) >= 0.80) 1.5 else 1
    crit <- if (enemy_mult == 1.5) TRUE else FALSE
    
    if (enemy$name == "Ember Dragon" && (rv$enemy_hp < 100)){
      enemy_atk <- 1.5*enemy_atk
      if (!rv$enrage){
        add_log("The Ember Dragon has become enraged!")
        rv$enrage <- TRUE
      }
    }
    
    if (rv$enemy_sleep) {
      if (runif(1) < 0.3) {
        rv$enemy_sleep <- FALSE
        add_log(enemy$name, " wakes up!")
      } else {
        add_log(enemy$name, " is fast asleep.")
        return(invisible())
      }
    }
    if (rv$enemy_stunned && runif(1, 0, 1) >= 0.70){
      add_log(enemy$name, " is stunned and cannot move.")
      return(invisible())
    }
    
    if ("physical" %in% move_types) {
      if (runif(1) < hero_spd / 100) {
        add_log(hero$name, " dodged ", enemy$name, "'s ", enemy_move$label, "!")
        return(invisible())
      }
      d <- calc_damage(enemy_atk, hero_def, enemy_mult, enemy_move$power)
      if (rv$guard){
        d <- max(1, round(d / 2))
      }
      rv$hp <- max(0, rv$hp - d)
      add_log(enemy$name, " uses ", enemy_move$label, " on ", hero$name, " for ", d, " damage.")
      if (crit) add_log("Critical hit! 50% attack boost!")
    } 
    if (rv$hp <= 0) rv$screen <- "defeat"
    if ("stat" %in% move_types) {
      apply_stat_move(enemy_move$id, hero$name, enemy$name)
    }
    if (any(startsWith(move_types, "condition"))) {
      apply_condition(move_types[startsWith(move_types, "condition")], "hero", hero$name)
    }
    if ("heal" %in% move_types){
      apply_heal(enemy_move$id, enemy$name, enemy$hp, d)
    }
    
    if (rv$poisoned){
      if (runif(1) < 0.2) {
        rv$poisoned <- FALSE
        add_log(hero$name, " recovers from poison!")
      }
      else{
        rv$hp <- rv$hp - floor(rv$hp * (1/8))
        add_log(hero$name, " takes poison damage.")
      }
    }
    if (rv$enemy_poisoned){
      if (runif(1) < 0.2) {
        rv$enemy_poisoned <- FALSE
        add_log(enemy$name, " recovers from poison!")
      }
      else{
        rv$enemy_hp <- rv$enemy_hp - floor(rv$enemy_hp * (1/8))
        add_log(enemy$name, " takes poison damage.")
      }
    }
    if (rv$hp <= 0) rv$screen <- "defeat"
  }
  
  next_wave <- function() {
    hero <- rv$hero
    clear_statuses(keep_hpoison = TRUE)
    heal <- round(0.4 * hero$hp)
    rv$hp <- min(hero$hp, rv$hp + heal)
    rv$enemy_idx <- rv$enemy_idx + 1
    rv$enemy_hp <- rv$wave$hp[rv$enemy_idx]
    
    rv$atk_mod <- 0; rv$def_mod <- 0; rv$spd_mod <- 0; rv$int_mod <- 0;
    rv$enemy_atk_mod <- 0; rv$enemy_mdef_mod <- 0; rv$enemy_spd_mod <- 0; rv$enemy_pdef_mod <- 0
    
    add_log("You rest and recover ", heal, " HP. Next enemy: ",
            rv$wave$name[rv$enemy_idx], "!")
    rv$screen <- "battle"
  }
  
  end_wave <- function() {
    enemy <- rv$wave[rv$enemy_idx, ]
    add_log(enemy$name, " is defeated!")
    
    if (rv$enemy_idx == nrow(rv$wave)) {
      rv$screen <- "victory"
      return(invisible())
    }
    
    rv$xp <- rv$xp + enemy$xp
    add_log("Gained ", enemy$xp, " XP!")
    
    if (rv$xp >= rv$xp_needed) {
      rv$xp <- rv$xp - rv$xp_needed
      rv$hero$level <- rv$hero$level + 1
      rv$xp_needed <- calc_xp_needed(rv$hero$level)
      rv$lvl_picks <- 2
      add_log(rv$hero$name, " reached Level ", rv$hero$level, "!")
      rv$screen <- "level_up"
    } else {
      next_wave()
    }
  }
  
  apply_level_up <- function(stat) {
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
    
    if (rv$xp >= rv$xp_needed) {
      rv$xp <- rv$xp - rv$xp_needed
      rv$hero$level <- rv$hero$level + 1
      rv$xp_needed <- calc_xp_needed(rv$hero$level)
      rv$lvl_picks <- 2
      add_log(rv$hero$name, " reached Level ", rv$hero$level, "!")
    } else {
      next_wave()
    }
  }
  
  play_round <- function(action) {
    hero <- rv$hero
    enemy <- rv$wave[rv$enemy_idx, ]
    rv$turn <- rv$turn + 1
    add_log(paste0("Turn ", rv$turn))
    rv$guard <- FALSE
    enemy_spd <- enemy$speed*calc_fraction(rv$enemy_spd_mod)
    hero_spd  <- hero$speed*calc_fraction(rv$spd_mod)
    enemy_first <- enemy_spd > hero_spd # ties go to the hero
    
    if (action == "guard") {
      rv$guard <- TRUE
      add_log(hero$name, " braces for the next hit.")
    }
    
    if (enemy_first) enemy_turn()
    if (rv$screen == "defeat") return(invisible())
    if (rv$enemy_hp <= 0) {
      end_wave()
      return(invisible())
    }
    
    if (action != "guard") player_turn(action)
    if (rv$screen == "defeat") return(invisible())
    if (rv$enemy_hp <= 0) {
      end_wave()
      return(invisible())
    }
    
    if (!enemy_first) enemy_turn()
    if (rv$screen == "defeat") return(invisible())
    if (rv$enemy_hp <= 0) {
      end_wave()
      return(invisible())
    }
  }
  
  observeEvent(input$start, start_game(input$hero_pick))
  lapply(moves$id, function(mid) {
    observeEvent(input[[paste0("move_", mid)]], play_round(mid), ignoreInit = TRUE)
  })
  lapply(c("hp", "attack", "intellect", "defense", "speed"), function(st) {
    observeEvent(input[[paste0("lvl_", st)]], apply_level_up(st), ignoreInit = TRUE)
  })
  observeEvent(input$guard,   play_round("guard"))
  observeEvent(input$restart, rv$screen <- "select")
  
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
    tagList(
      lapply(seq_len(nrow(m)), function(i) {
        div(class = "move-choice",
            actionButton(paste0("move_", m$id[i]), m$label[i], class = "btn-move btn-primary"),
            div(class = "move-desc", move_descriptions[m$id[i]]))
      }),
      div(class = "move-choice",
          actionButton("guard", "Guard", class = "btn-move btn-info"),
          div(class = "move-desc", "Halves the next physical hit this turn"))
    )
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
                 h2("Level Up!"),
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
    
    if (rv$screen == "victory") {
      return(div(class = "card",
                 h2("Victory!"),
                 p("The ", strong(rv$wave$name[nrow(rv$wave)]), " has fallen."),
                 p("You wake up in Professor Sparks’ office as he finishes jotting something down."),
                 p("He hands you a slip worth 2 points of extra credit before walking away."),
                 h3("Thanks for playing!"),
                 actionButton("restart", "Play again", class = "btn-success")
      ))
    }
    
    if (rv$screen == "defeat") {
      return(div(class = "card",
                 h2("Defeated..."),
                 p("Your hero falls, and you hear a booming voice echoing from the sky:"),
                 p("“Insufficient sample size. Run the trial again.”"),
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
                    div(class = "status-row",
                        if (rv$poisoned) tags$span(class = "status poison", `data-tip` = "Poison damage is floor(current HP / 8) when it triggers, potentially after each character's turn.", "Poisoned"),
                        if (rv$stunned) tags$span(class = "status stun", `data-tip` = "30% chance to lose your action when you try to move.", "Stunned"),
                        if (rv$sleep) tags$span(class = "status sleep", `data-tip` = "30% chance to wake up when you try to act; otherwise you cannot move.", "Asleep"),
                        stat_badges(
                          c(ATK = rv$atk_mod, INT = rv$int_mod, DEF = rv$def_mod, SPD = rv$spd_mod),
                          c("Affects physical attacks.", "Affects magic attacks.",
                            "Affects damage taken.", "Affects attack order and dodging.")
                        ))
      )),
      column(6, div(class = "card",
                    h3(enemy$name),
                    hp_bar(rv$enemy_hp, enemy$hp, "#e53935", " HP"),
                    div(class = "status-row",
                        if (rv$enemy_poisoned) tags$span(class = "status poison", `data-tip` = "Poison damage is floor(current HP / 8) when it triggers, potentially after each character's turn.", "Poisoned"),
                        if (rv$enemy_stunned) tags$span(class = "status stun", `data-tip` = "30% chance to lose an action when trying to move.", "Stunned"),
                        if (rv$enemy_sleep) tags$span(class = "status sleep", `data-tip` = "30% chance to wake up when trying to act; otherwise cannot move.", "Asleep"),
                        stat_badges(
                          c(ATK = rv$enemy_atk_mod, PDEF = rv$enemy_pdef_mod,
                            MDEF = rv$enemy_mdef_mod, SPD = rv$enemy_spd_mod),
                          c("Affects physical attacks.", "Affects physical damage taken.",
                            "Affects magic damage taken.", "Affects attack order and dodging.")
                        )),
                    p("Enemy ", rv$enemy_idx, " of ", nrow(rv$wave))
      )),
      column(12, div(class = "action-panel", style = "text-align:center;",
                     h4("Choose your action"),
                     uiOutput("move_buttons")
      )),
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