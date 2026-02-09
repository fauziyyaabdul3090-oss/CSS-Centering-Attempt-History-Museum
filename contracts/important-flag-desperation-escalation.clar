;; title: important-flag-desperation-escalation
;; version: 1.0.0
;; summary: Tracks the progression from normal CSS to !important nuclear options
;; description: Documents the well-known CSS specificity desperation escalation path:
;;              color: red -> !important -> inline style -> inline !important -> Stack Overflow

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-level (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-stage (err u204))
(define-constant err-already-exists (err u205))

;; Escalation levels
(define-constant level-normal u1)
(define-constant level-important u2)
(define-constant level-inline u3)
(define-constant level-inline-important u4)
(define-constant level-stackoverflow u5)

;; Maximum lengths
(define-constant max-context-length u256)
(define-constant max-url-length u256)
(define-constant max-solution-length u512)

;; Data Variables
(define-data-var escalation-counter uint u0)
(define-data-var total-escalations uint u0)
(define-data-var successful-resolutions uint u0)
(define-data-var stackoverflow-resorts uint u0)

;; Statistics for each escalation level
(define-data-var level-1-count uint u0)
(define-data-var level-2-count uint u0)
(define-data-var level-3-count uint u0)
(define-data-var level-4-count uint u0)
(define-data-var level-5-count uint u0)

;; Data Maps

;; Main escalation tracking
(define-map escalation-records
  { escalation-id: uint }
  {
    developer: principal,
    current-level: uint,
    context: (string-ascii 256),
    started-at: uint,
    last-updated: uint,
    resolved: bool,
    stackoverflow-url: (optional (string-ascii 256)),
    time-to-resolution: uint,
    final-solution: (optional (string-ascii 512))
  }
)

;; Track escalation stages history
(define-map escalation-stages
  { escalation-id: uint, stage: uint }
  {
    level: uint,
    timestamp: uint,
    notes: (string-ascii 256),
    success: bool
  }
)

;; Developer escalation statistics
(define-map developer-stats
  { developer: principal }
  {
    total-escalations: uint,
    resolved-count: uint,
    average-time: uint,
    stackoverflow-count: uint,
    nuclear-option-count: uint,
    last-escalation-id: uint
  }
)

;; Community wisdom - successful solutions
(define-map solution-library
  { solution-id: uint }
  {
    context: (string-ascii 256),
    solution: (string-ascii 512),
    contributed-by: principal,
    helpful-votes: uint,
    block-height: uint
  }
)

;; Track solution votes
(define-map solution-votes
  { solution-id: uint, voter: principal }
  { voted-helpful: bool }
)

;; Public Functions

;; Start a new escalation tracking session
(define-public (start-escalation (context (string-ascii 256)))
  (let
    (
      (escalation-id (+ (var-get escalation-counter) u1))
      (developer tx-sender)
    )
    ;; Store initial escalation record
    (map-set escalation-records
      { escalation-id: escalation-id }
      {
        developer: developer,
        current-level: level-normal,
        context: context,
        started-at: stacks-block-height,
        last-updated: stacks-block-height,
        resolved: false,
        stackoverflow-url: none,
        time-to-resolution: u0,
        final-solution: none
      }
    )
    
    ;; Record first stage
    (map-set escalation-stages
      { escalation-id: escalation-id, stage: u1 }
      {
        level: level-normal,
        timestamp: stacks-block-height,
        notes: "Started with normal CSS",
        success: false
      }
    )
    
    ;; Update counters
    (var-set escalation-counter escalation-id)
    (var-set total-escalations (+ (var-get total-escalations) u1))
    (var-set level-1-count (+ (var-get level-1-count) u1))
    
    (ok escalation-id)
  )
)

;; Escalate to next level
(define-public (escalate (escalation-id uint) (notes (string-ascii 256)))
  (let
    (
      (record (unwrap! (map-get? escalation-records { escalation-id: escalation-id }) err-not-found))
      (developer tx-sender)
      (current-level (get current-level record))
      (next-level (+ current-level u1))
    )
    ;; Validate authorization
    (asserts! (is-eq developer (get developer record)) err-unauthorized)
    
    ;; Validate not already resolved
    (asserts! (not (get resolved record)) err-invalid-stage)
    
    ;; Validate can escalate
    (asserts! (<= next-level level-stackoverflow) err-invalid-level)
    
    ;; Count stages for this escalation
    (let
      ((stage-count (+ current-level u1)))
      
      ;; Record new stage
      (map-set escalation-stages
        { escalation-id: escalation-id, stage: stage-count }
        {
          level: next-level,
          timestamp: stacks-block-height,
          notes: notes,
          success: false
        }
      )
      
      ;; Update main record
      (map-set escalation-records
        { escalation-id: escalation-id }
        (merge record {
          current-level: next-level,
          last-updated: stacks-block-height
        })
      )
      
      ;; Update level counters
      (if (is-eq next-level level-important)
        (var-set level-2-count (+ (var-get level-2-count) u1))
        (if (is-eq next-level level-inline)
          (var-set level-3-count (+ (var-get level-3-count) u1))
          (if (is-eq next-level level-inline-important)
            (var-set level-4-count (+ (var-get level-4-count) u1))
            (var-set level-5-count (+ (var-get level-5-count) u1))
          )
        )
      )
      
      (ok next-level)
    )
  )
)

;; Mark escalation as resolved
(define-public (resolve-escalation 
    (escalation-id uint)
    (solution (string-ascii 512))
    (stackoverflow-url (optional (string-ascii 256))))
  (let
    (
      (record (unwrap! (map-get? escalation-records { escalation-id: escalation-id }) err-not-found))
      (developer tx-sender)
      (time-elapsed (- stacks-block-height (get started-at record)))
    )
    ;; Validate authorization
    (asserts! (is-eq developer (get developer record)) err-unauthorized)
    
    ;; Update record as resolved
    (map-set escalation-records
      { escalation-id: escalation-id }
      (merge record {
        resolved: true,
        time-to-resolution: time-elapsed,
        final-solution: (some solution),
        stackoverflow-url: stackoverflow-url,
        last-updated: stacks-block-height
      })
    )
    
    ;; Update global stats
    (var-set successful-resolutions (+ (var-get successful-resolutions) u1))
    
    ;; If Stack Overflow was used, increment counter
    (if (is-some stackoverflow-url)
      (var-set stackoverflow-resorts (+ (var-get stackoverflow-resorts) u1))
      true
    )
    
    ;; Update developer stats
    (let
      (
        (dev-stats (default-to
          {
            total-escalations: u0,
            resolved-count: u0,
            average-time: u0,
            stackoverflow-count: u0,
            nuclear-option-count: u0,
            last-escalation-id: u0
          }
          (map-get? developer-stats { developer: developer })
        ))
      )
      (map-set developer-stats
        { developer: developer }
        {
          total-escalations: (+ (get total-escalations dev-stats) u1),
          resolved-count: (+ (get resolved-count dev-stats) u1),
          average-time: (/ (+ (* (get average-time dev-stats) (get resolved-count dev-stats)) time-elapsed)
                           (+ (get resolved-count dev-stats) u1)),
          stackoverflow-count: (if (is-some stackoverflow-url)
            (+ (get stackoverflow-count dev-stats) u1)
            (get stackoverflow-count dev-stats)),
          nuclear-option-count: (if (>= (get current-level record) level-inline-important)
            (+ (get nuclear-option-count dev-stats) u1)
            (get nuclear-option-count dev-stats)),
          last-escalation-id: escalation-id
        }
      )
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get escalation record
(define-read-only (get-escalation (escalation-id uint))
  (map-get? escalation-records { escalation-id: escalation-id })
)

;; Get specific stage details
(define-read-only (get-stage (escalation-id uint) (stage uint))
  (map-get? escalation-stages { escalation-id: escalation-id, stage: stage })
)

;; Get developer statistics
(define-read-only (get-developer-statistics (developer principal))
  (map-get? developer-stats { developer: developer })
)

;; Get global escalation statistics
(define-read-only (get-global-statistics)
  (ok {
    total-escalations: (var-get total-escalations),
    successful-resolutions: (var-get successful-resolutions),
    stackoverflow-resorts: (var-get stackoverflow-resorts),
    level-distributions: {
      normal: (var-get level-1-count),
      important: (var-get level-2-count),
      inline: (var-get level-3-count),
      inline-important: (var-get level-4-count),
      stackoverflow: (var-get level-5-count)
    }
  })
)

;; Get level description
(define-read-only (get-level-description (level uint))
  (if (is-eq level level-normal)
    (ok "Normal CSS: color: red")
    (if (is-eq level level-important)
      (ok "First Escalation: color: red !important")
      (if (is-eq level level-inline)
        (ok "Inline Style: style='color: red'")
        (if (is-eq level level-inline-important)
          (ok "Nuclear Option: style='color: red !important'")
          (if (is-eq level level-stackoverflow)
            (ok "Final Resort: Stack Overflow")
            err-invalid-level
          )
        )
      )
    )
  )
)

;; Calculate success rate
(define-read-only (get-success-rate)
  (let
    (
      (total (var-get total-escalations))
      (resolved (var-get successful-resolutions))
    )
    (if (> total u0)
      (ok (/ (* resolved u100) total))
      (ok u0)
    )
  )
)

;; Get most common escalation level
(define-read-only (get-most-common-level)
  (let
    (
      (l1 (var-get level-1-count))
      (l2 (var-get level-2-count))
      (l3 (var-get level-3-count))
      (l4 (var-get level-4-count))
      (l5 (var-get level-5-count))
    )
    (if (and (>= l5 l1) (>= l5 l2) (>= l5 l3) (>= l5 l4))
      (ok u5)
      (if (and (>= l4 l1) (>= l4 l2) (>= l4 l3))
        (ok u4)
        (if (and (>= l3 l1) (>= l3 l2))
          (ok u3)
          (if (>= l2 l1)
            (ok u2)
            (ok u1)
          )
        )
      )
    )
  )
)

