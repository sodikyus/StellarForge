;; StellarForge - Cosmic Trading Station
;; An interstellar exchange for asteroid mining and resource trading

;; Constants
(define-constant station-commander tx-sender)
(define-constant err-commander-only (err u300))
(define-constant err-access-denied (err u301))
(define-constant err-invalid-cargo (err u302))
(define-constant err-empty-hold (err u303))
(define-constant err-nebula-missing (err u304))
(define-constant err-banned-element (err u305))
(define-constant err-wormhole-collapse (err u306))
(define-constant err-nebula-exists (err u307))
(define-constant err-asteroid-depleted (err u308))
(define-constant err-excessive-taxation (err u309))
(define-constant err-solar-storm (err u310))

;; Data Variables
(define-data-var station-lockdown bool false)
(define-data-var cosmic-tax uint u35) ;; 0.35% trading tax
(define-data-var active-nebulae uint u0)

;; Data Maps
(define-map stellar-nebulae
  { element-x: principal, element-y: principal }
  {
    mass-x: uint,
    mass-y: uint,
    stellar-bonds: uint,
    tax-collected-x: uint,
    tax-collected-y: uint,
    discovered-at: uint
  }
)

(define-map miner-bonds
  { miner: principal, element-x: principal, element-y: principal }
  { bond-crystals: uint }
)

(define-map approved-elements principal bool)

(define-map nebula-coordinates
  { element-x: principal, element-y: principal }
  bool
)

;; Private Functions
(define-private (is-station-commander)
  (is-eq tx-sender station-commander)
)

(define-private (is-solar-storm-active)
  (var-get station-lockdown)
)

(define-private (calculate-stellar-order (element-x principal) (element-y principal))
  (if (< (unwrap-panic (to-consensus-buff? element-x)) 
         (unwrap-panic (to-consensus-buff? element-y)))
    { element-x: element-x, element-y: element-y }
    { element-x: element-y, element-y: element-x }
  )
)

(define-private (compute-fusion-yield (cargo-in uint) (mass-in uint) (mass-out uint))
  (let (
    (tax-adjusted-cargo (- cargo-in (/ (* cargo-in (var-get cosmic-tax)) u10000)))
    (fusion-energy (* tax-adjusted-cargo mass-out))
    (gravitational-pull (+ mass-in tax-adjusted-cargo))
  )
    (/ fusion-energy gravitational-pull)
  )
)

(define-private (forge-initial-bonds (mass-x uint) (mass-y uint))
  (if (< mass-x mass-y)
    mass-x
    mass-y
  )
)

;; Public Functions

;; Station Command Functions
(define-public (initiate-lockdown (lockdown bool))
  (begin
    (asserts! (is-station-commander) err-commander-only)
    (ok (var-set station-lockdown lockdown))
  )
)

(define-public (adjust-cosmic-tax (new-tax uint))
  (begin
    (asserts! (is-station-commander) err-commander-only)
    (asserts! (<= new-tax u1200) err-excessive-taxation) ;; Max 12%
    (ok (var-set cosmic-tax new-tax))
  )
)

(define-public (approve-element (element principal))
  (begin
    (asserts! (is-station-commander) err-commander-only)
    (ok (map-set approved-elements element true))
  )
)

(define-public (ban-element (element principal))
  (begin
    (asserts! (is-station-commander) err-commander-only)
    (ok (map-set approved-elements element false))
  )
)

;; Nebula Management
(define-public (discover-nebula (element-x principal) (element-y principal) (mass-x uint) (mass-y uint))
  (let (
    (stellar-order (calculate-stellar-order element-x element-y))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (initial-bonds (forge-initial-bonds mass-x mass-y))
  )
    (asserts! (not (is-solar-storm-active)) err-solar-storm)
    (asserts! (> mass-x u0) err-invalid-cargo)
    (asserts! (> mass-y u0) err-invalid-cargo)
    (asserts! (is-none (map-get? stellar-nebulae nebula-coords)) err-nebula-exists)
    
    ;; Create the nebula
    (map-set stellar-nebulae nebula-coords {
      mass-x: mass-x,
      mass-y: mass-y,
      stellar-bonds: initial-bonds,
      tax-collected-x: u0,
      tax-collected-y: u0,
      discovered-at: stacks-block-height
    })
    
    ;; Register nebula coordinates
    (map-set nebula-coordinates nebula-coords true)
    
    ;; Award initial bonds to discoverer
    (map-set miner-bonds
      { miner: tx-sender, element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) }
      { bond-crystals: initial-bonds }
    )
    
    ;; Count new nebula
    (var-set active-nebulae (+ (var-get active-nebulae) u1))
    
    (ok initial-bonds)
  )
)

(define-public (mine-asteroid (element-x principal) (element-y principal) (mass-x uint) (mass-y uint) (min-bonds uint))
  (let (
    (stellar-order (calculate-stellar-order element-x element-y))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (nebula-data (unwrap! (map-get? stellar-nebulae nebula-coords) err-nebula-missing))
    (miner-coords { miner: tx-sender, element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (current-bonds (default-to u0 (get bond-crystals (map-get? miner-bonds miner-coords))))
    (bonds-from-x (/ (* mass-x (get stellar-bonds nebula-data)) (get mass-x nebula-data)))
    (bonds-from-y (/ (* mass-y (get stellar-bonds nebula-data)) (get mass-y nebula-data)))
    (new-bonds (if (< bonds-from-x bonds-from-y) bonds-from-x bonds-from-y))
  )
    (asserts! (not (is-solar-storm-active)) err-solar-storm)
    (asserts! (> mass-x u0) err-invalid-cargo)
    (asserts! (> mass-y u0) err-invalid-cargo)
    (asserts! (>= new-bonds min-bonds) err-wormhole-collapse)
    
    ;; Update nebula masses
    (map-set stellar-nebulae nebula-coords
      (merge nebula-data {
        mass-x: (+ (get mass-x nebula-data) mass-x),
        mass-y: (+ (get mass-y nebula-data) mass-y),
        stellar-bonds: (+ (get stellar-bonds nebula-data) new-bonds)
      })
    )
    
    ;; Update miner's bonds
    (map-set miner-bonds miner-coords { bond-crystals: (+ current-bonds new-bonds) })
    
    (ok new-bonds)
  )
)

(define-public (extract-resources (element-x principal) (element-y principal) (bonds-to-burn uint) (min-mass-x uint) (min-mass-y uint))
  (let (
    (stellar-order (calculate-stellar-order element-x element-y))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (nebula-data (unwrap! (map-get? stellar-nebulae nebula-coords) err-nebula-missing))
    (miner-coords { miner: tx-sender, element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (miner-bond-data (unwrap! (map-get? miner-bonds miner-coords) err-empty-hold))
    (extracted-mass-x (/ (* bonds-to-burn (get mass-x nebula-data)) (get stellar-bonds nebula-data)))
    (extracted-mass-y (/ (* bonds-to-burn (get mass-y nebula-data)) (get stellar-bonds nebula-data)))
  )
    (asserts! (not (is-solar-storm-active)) err-solar-storm)
    (asserts! (> bonds-to-burn u0) err-invalid-cargo)
    (asserts! (>= (get bond-crystals miner-bond-data) bonds-to-burn) err-empty-hold)
    (asserts! (>= extracted-mass-x min-mass-x) err-wormhole-collapse)
    (asserts! (>= extracted-mass-y min-mass-y) err-wormhole-collapse)
    
    ;; Update nebula state
    (map-set stellar-nebulae nebula-coords
      (merge nebula-data {
        mass-x: (- (get mass-x nebula-data) extracted-mass-x),
        mass-y: (- (get mass-y nebula-data) extracted-mass-y),
        stellar-bonds: (- (get stellar-bonds nebula-data) bonds-to-burn)
      })
    )
    
    ;; Update miner's bonds
    (map-set miner-bonds miner-coords 
      { bond-crystals: (- (get bond-crystals miner-bond-data) bonds-to-burn) }
    )
    
    (ok { mass-x: extracted-mass-x, mass-y: extracted-mass-y })
  )
)

;; Fusion Trading Functions
(define-public (execute-fusion-exact (element-in principal) (element-out principal) (cargo-in uint) (min-cargo-out uint))
  (let (
    (stellar-order (calculate-stellar-order element-in element-out))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (nebula-data (unwrap! (map-get? stellar-nebulae nebula-coords) err-nebula-missing))
    (is-element-x-in (is-eq element-in (get element-x stellar-order)))
    (mass-in (if is-element-x-in (get mass-x nebula-data) (get mass-y nebula-data)))
    (mass-out (if is-element-x-in (get mass-y nebula-data) (get mass-x nebula-data)))
    (cargo-out (compute-fusion-yield cargo-in mass-in mass-out))
    (tax-amount (/ (* cargo-in (var-get cosmic-tax)) u10000))
  )
    (asserts! (not (is-solar-storm-active)) err-solar-storm)
    (asserts! (> cargo-in u0) err-invalid-cargo)
    (asserts! (>= cargo-out min-cargo-out) err-wormhole-collapse)
    (asserts! (> mass-out cargo-out) err-asteroid-depleted)
    
    ;; Update nebula state and tax collection
    (map-set stellar-nebulae nebula-coords
      (if is-element-x-in
        (merge nebula-data {
          mass-x: (+ (get mass-x nebula-data) cargo-in),
          mass-y: (- (get mass-y nebula-data) cargo-out),
          tax-collected-x: (+ (get tax-collected-x nebula-data) tax-amount)
        })
        (merge nebula-data {
          mass-x: (- (get mass-x nebula-data) cargo-out),
          mass-y: (+ (get mass-y nebula-data) cargo-in),
          tax-collected-y: (+ (get tax-collected-y nebula-data) tax-amount)
        })
      )
    )
    
    (ok cargo-out)
  )
)

(define-public (reverse-fusion-exact (element-in principal) (element-out principal) (cargo-out uint) (max-cargo-in uint))
  (let (
    (stellar-order (calculate-stellar-order element-in element-out))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (nebula-data (unwrap! (map-get? stellar-nebulae nebula-coords) err-nebula-missing))
    (is-element-x-in (is-eq element-in (get element-x stellar-order)))
    (mass-in (if is-element-x-in (get mass-x nebula-data) (get mass-y nebula-data)))
    (mass-out (if is-element-x-in (get mass-y nebula-data) (get mass-x nebula-data)))
    (cargo-in-needed (+ (/ (* cargo-out mass-in) (- mass-out cargo-out)) u1))
    (tax-amount (/ (* cargo-in-needed (var-get cosmic-tax)) u10000))
  )
    (asserts! (not (is-solar-storm-active)) err-solar-storm)
    (asserts! (> cargo-out u0) err-invalid-cargo)
    (asserts! (<= cargo-in-needed max-cargo-in) err-wormhole-collapse)
    (asserts! (> mass-out cargo-out) err-asteroid-depleted)
    
    ;; Update nebula state and tax collection
    (map-set stellar-nebulae nebula-coords
      (if is-element-x-in
        (merge nebula-data {
          mass-x: (+ (get mass-x nebula-data) cargo-in-needed),
          mass-y: (- (get mass-y nebula-data) cargo-out),
          tax-collected-x: (+ (get tax-collected-x nebula-data) tax-amount)
        })
        (merge nebula-data {
          mass-x: (- (get mass-x nebula-data) cargo-out),
          mass-y: (+ (get mass-y nebula-data) cargo-in-needed),
          tax-collected-y: (+ (get tax-collected-y nebula-data) tax-amount)
        })
      )
    )
    
    (ok cargo-in-needed)
  )
)

;; Read-only Functions
(define-read-only (scan-nebula (element-x principal) (element-y principal))
  (let (
    (stellar-order (calculate-stellar-order element-x element-y))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
  )
    (map-get? stellar-nebulae nebula-coords)
  )
)

(define-read-only (check-miner-bonds (miner principal) (element-x principal) (element-y principal))
  (let (
    (stellar-order (calculate-stellar-order element-x element-y))
    (miner-coords { miner: miner, element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
  )
    (default-to u0 (get bond-crystals (map-get? miner-bonds miner-coords)))
  )
)

(define-read-only (simulate-fusion (element-in principal) (element-out principal) (cargo-in uint))
  (let (
    (stellar-order (calculate-stellar-order element-in element-out))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
    (nebula-data (map-get? stellar-nebulae nebula-coords))
  )
    (match nebula-data
      nebula
      (let (
        (is-element-x-in (is-eq element-in (get element-x stellar-order)))
        (mass-in (if is-element-x-in (get mass-x nebula) (get mass-y nebula)))
        (mass-out (if is-element-x-in (get mass-y nebula) (get mass-x nebula)))
      )
        (ok (compute-fusion-yield cargo-in mass-in mass-out))
      )
      err-nebula-missing
    )
  )
)

(define-read-only (station-status)
  {
    commander: station-commander,
    lockdown: (var-get station-lockdown),
    cosmic-tax: (var-get cosmic-tax),
    active-nebulae: (var-get active-nebulae)
  }
)

(define-read-only (nebula-exists (element-x principal) (element-y principal))
  (let (
    (stellar-order (calculate-stellar-order element-x element-y))
    (nebula-coords { element-x: (get element-x stellar-order), element-y: (get element-y stellar-order) })
  )
    (default-to false (map-get? nebula-coordinates nebula-coords))
  )
)

(define-read-only (is-element-approved (element principal))
  (default-to false (map-get? approved-elements element))
)