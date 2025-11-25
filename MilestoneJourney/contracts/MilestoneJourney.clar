;; MilestoneJourney - Progressive Achievement Protocol
;; A smart contract for tracking wealth accumulation through milestone-based progress

;; Constants
(define-constant journey-guide tx-sender)
(define-constant err-guide-only (err u100))
(define-constant err-journey-not-found (err u101))
(define-constant err-journey-active (err u102))
(define-constant err-insufficient-progress (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-journey-paused (err u105))
(define-constant err-unauthorized-action (err u106))

;; Data Variables
(define-data-var total-journeys-started uint u0)
(define-data-var detour-cost-rate uint u100) ;; 1% = 100 basis points

;; Data Maps
(define-map active-journeys
  { traveler: principal }
  {
    journey-title: (string-ascii 50),
    destination-value: uint,
    progress-accumulated: uint,
    stride-size: uint,
    stride-interval-blocks: uint, ;; blocks between regular strides
    last-stride-block: uint,
    journey-started-block: uint,
    journey-enabled: bool,
    reinvest-achievements: bool
  }
)

(define-map traveler-records
  { traveler: principal }
  { 
    total-steps-forward: uint,
    total-steps-back: uint,
    achievement-points: uint
  }
)

(define-map journey-logbook
  { traveler: principal, log-entry: uint }
  {
    entry-amount: uint,
    block-logged: uint,
    entry-category: (string-ascii 20) ;; "stride", "checkpoint", "achievement"
  }
)

(define-map traveler-log-count
  { traveler: principal }
  { entry-count: uint }
)

;; Read-only functions
(define-read-only (get-journey-status (traveler principal))
  (map-get? active-journeys { traveler: traveler })
)

(define-read-only (get-traveler-records (traveler principal))
  (default-to 
    { total-steps-forward: u0, total-steps-back: u0, achievement-points: u0 }
    (map-get? traveler-records { traveler: traveler })
  )
)

(define-read-only (get-logbook-entry (traveler principal) (log-entry uint))
  (map-get? journey-logbook { traveler: traveler, log-entry: log-entry })
)

(define-read-only (get-detour-cost)
  (var-get detour-cost-rate)
)

(define-read-only (calculate-journey-completion (traveler principal))
  (let (
    (journey (unwrap! (get-journey-status traveler) (err err-journey-not-found)))
  )
    (ok {
      completion-rate: (/ (* (get progress-accumulated journey) u10000) (get destination-value journey)),
      distance-remaining: (- (get destination-value journey) (get progress-accumulated journey))
    })
  )
)

(define-read-only (get-log-entries (traveler principal))
  (default-to 
    { entry-count: u0 }
    (map-get? traveler-log-count { traveler: traveler })
  )
)

(define-read-only (get-current-height)
  stacks-block-height
)

;; Public functions
(define-public (begin-journey 
  (journey-title (string-ascii 50))
  (destination-value uint)
  (stride-size uint)
  (stride-interval-blocks uint)
  (reinvest-achievements bool)
)
  (let (
    (existing-journey (get-journey-status tx-sender))
    (start-block stacks-block-height)
  )
    (asserts! (is-none existing-journey) err-journey-active)
    (asserts! (> destination-value u0) err-invalid-input)
    
    (map-set active-journeys
      { traveler: tx-sender }
      {
        journey-title: journey-title,
        destination-value: destination-value,
        progress-accumulated: u0,
        stride-size: stride-size,
        stride-interval-blocks: stride-interval-blocks,
        last-stride-block: start-block,
        journey-started-block: start-block,
        journey-enabled: true,
        reinvest-achievements: reinvest-achievements
      }
    )
    
    (var-set total-journeys-started (+ (var-get total-journeys-started) u1))
    (ok true)
  )
)

(define-public (take-stride (stride-amount uint))
  (let (
    (journey (unwrap! (get-journey-status tx-sender) err-journey-not-found))
    (records (get-traveler-records tx-sender))
    (log-id (get entry-count (get-log-entries tx-sender)))
    (current-block stacks-block-height)
  )
    (asserts! (> stride-amount u0) err-invalid-input)
    (asserts! (get journey-enabled journey) err-journey-paused)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? stride-amount tx-sender (as-contract tx-sender)))
    
    ;; Update journey progress
    (map-set active-journeys
      { traveler: tx-sender }
      (merge journey {
        progress-accumulated: (+ (get progress-accumulated journey) stride-amount),
        last-stride-block: current-block
      })
    )
    
    ;; Update traveler records
    (map-set traveler-records
      { traveler: tx-sender }
      (merge records {
        total-steps-forward: (+ (get total-steps-forward records) stride-amount)
      })
    )
    
    ;; Log the stride
    (map-set journey-logbook
      { traveler: tx-sender, log-entry: log-id }
      {
        entry-amount: stride-amount,
        block-logged: current-block,
        entry-category: "stride"
      }
    )
    
    ;; Increment log counter
    (map-set traveler-log-count
      { traveler: tx-sender }
      { entry-count: (+ log-id u1) }
    )
    
    (ok true)
  )
)

(define-public (take-detour (detour-amount uint))
  (let (
    (journey (unwrap! (get-journey-status tx-sender) err-journey-not-found))
    (records (get-traveler-records tx-sender))
    (cost-amount (/ (* detour-amount (var-get detour-cost-rate)) u10000))
    (net-detour (- detour-amount cost-amount))
  )
    (asserts! (> detour-amount u0) err-invalid-input)
    (asserts! (>= (get progress-accumulated journey) detour-amount) err-insufficient-progress)
    
    ;; Transfer STX from contract to traveler (minus cost)
    (try! (as-contract (stx-transfer? net-detour tx-sender tx-sender)))
    
    ;; Update journey progress
    (map-set active-journeys
      { traveler: tx-sender }
      (merge journey {
        progress-accumulated: (- (get progress-accumulated journey) detour-amount)
      })
    )
    
    ;; Update traveler records
    (map-set traveler-records
      { traveler: tx-sender }
      (merge records {
        total-steps-back: (+ (get total-steps-back records) detour-amount)
      })
    )
    
    (ok net-detour)
  )
)

(define-public (update-destination (new-destination uint))
  (let (
    (journey (unwrap! (get-journey-status tx-sender) err-journey-not-found))
  )
    (asserts! (> new-destination u0) err-invalid-input)
    
    (map-set active-journeys
      { traveler: tx-sender }
      (merge journey { destination-value: new-destination })
    )
    (ok true)
  )
)

(define-public (toggle-journey-state)
  (let (
    (journey (unwrap! (get-journey-status tx-sender) err-journey-not-found))
  )
    (map-set active-journeys
      { traveler: tx-sender }
      (merge journey { journey-enabled: (not (get journey-enabled journey)) })
    )
    (ok (not (get journey-enabled journey)))
  )
)

(define-public (grant-achievement-bonus (recipient principal) (bonus-amount uint))
  (let (
    (journey (unwrap! (get-journey-status recipient) err-journey-not-found))
    (records (get-traveler-records recipient))
    (log-id (get entry-count (get-log-entries recipient)))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq tx-sender journey-guide) err-guide-only)
    (asserts! (> bonus-amount u0) err-invalid-input)
    
    ;; Update journey progress
    (map-set active-journeys
      { traveler: recipient }
      (merge journey {
        progress-accumulated: (+ (get progress-accumulated journey) bonus-amount)
      })
    )
    
    ;; Update traveler records with achievement points
    (map-set traveler-records
      { traveler: recipient }
      (merge records {
        achievement-points: (+ (get achievement-points records) bonus-amount)
      })
    )
    
    ;; Log as achievement
    (map-set journey-logbook
      { traveler: recipient, log-entry: log-id }
      {
        entry-amount: bonus-amount,
        block-logged: current-block,
        entry-category: "achievement"
      }
    )
    
    (map-set traveler-log-count
      { traveler: recipient }
      { entry-count: (+ log-id u1) }
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (adjust-detour-cost (new-cost uint))
  (begin
    (asserts! (is-eq tx-sender journey-guide) err-guide-only)
    (asserts! (<= new-cost u1000) err-invalid-input) ;; Max 10%
    (var-set detour-cost-rate new-cost)
    (ok true)
  )
)