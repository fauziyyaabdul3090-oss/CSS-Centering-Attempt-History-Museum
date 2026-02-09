;; title: flexbox-vs-grid-decision-paralysis
;; version: 1.0.0
;; summary: Logs time spent deliberating between Flexbox and Grid for simple layout tasks
;; description: This contract tracks developer decision paralysis when choosing between
;;              layout systems for trivial tasks that should take seconds.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-time (err u102))
(define-constant err-invalid-choice (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-voted (err u105))

;; Minimum time in minutes to record (prevents spam)
(define-constant min-deliberation-time u1)

;; Maximum description length
(define-constant max-description-length u256)

;; Data Variables
(define-data-var session-counter uint u0)
(define-data-var total-time-wasted uint u0)
(define-data-var flexbox-count uint u0)
(define-data-var grid-count uint u0)
(define-data-var still-undecided-count uint u0)

;; Data Maps

;; Stores deliberation session records
(define-map deliberation-sessions
  { session-id: uint }
  {
    developer: principal,
    time-spent-minutes: uint,
    task-description: (string-ascii 256),
    final-choice: (string-ascii 20),
    block-height: uint,
    timestamp: uint,
    was-overkill: bool,
    votes-overkill: uint,
    votes-justified: uint
  }
)

;; Tracks sessions by developer
(define-map developer-sessions
  { developer: principal }
  {
    total-sessions: uint,
    total-time-wasted: uint,
    last-session-id: uint
  }
)

;; Tracks voting on whether a choice was overkill
(define-map session-votes
  { session-id: uint, voter: principal }
  { voted-overkill: bool }
)

;; Leaderboard for most time wasted
(define-map time-wasted-leaders
  { rank: uint }
  { developer: principal, total-time: uint }
)

;; Public Functions

;; Record a new deliberation session
(define-public (record-session 
    (time-spent uint)
    (task-description (string-ascii 256))
    (final-choice (string-ascii 20)))
  (let
    (
      (session-id (+ (var-get session-counter) u1))
      (developer tx-sender)
      (current-stats (default-to 
        { total-sessions: u0, total-time-wasted: u0, last-session-id: u0 }
        (map-get? developer-sessions { developer: developer })))
    )
    ;; Validate inputs
    (asserts! (>= time-spent min-deliberation-time) err-invalid-time)
    (asserts! (or 
      (is-eq final-choice "flexbox")
      (is-eq final-choice "grid")
      (is-eq final-choice "undecided"))
      err-invalid-choice)
    
    ;; Store session data
    (map-set deliberation-sessions
      { session-id: session-id }
      {
        developer: developer,
        time-spent-minutes: time-spent,
        task-description: task-description,
        final-choice: final-choice,
        block-height: stacks-block-height,
        timestamp: stacks-block-height,
        was-overkill: false,
        votes-overkill: u0,
        votes-justified: u0
      }
    )
    
    ;; Update developer stats
    (map-set developer-sessions
      { developer: developer }
      {
        total-sessions: (+ (get total-sessions current-stats) u1),
        total-time-wasted: (+ (get total-time-wasted current-stats) time-spent),
        last-session-id: session-id
      }
    )
    
    ;; Update global counters
    (var-set session-counter session-id)
    (var-set total-time-wasted (+ (var-get total-time-wasted) time-spent))
    
    ;; Update choice counters
    (if (is-eq final-choice "flexbox")
      (var-set flexbox-count (+ (var-get flexbox-count) u1))
      (if (is-eq final-choice "grid")
        (var-set grid-count (+ (var-get grid-count) u1))
        (var-set still-undecided-count (+ (var-get still-undecided-count) u1))
      )
    )
    
    (ok session-id)
  )
)

;; Vote on whether a session's choice was overkill
(define-public (vote-on-session (session-id uint) (is-overkill bool))
  (let
    (
      (session-data (unwrap! (map-get? deliberation-sessions { session-id: session-id }) err-not-found))
      (voter tx-sender)
    )
    ;; Check if already voted
    (asserts! (is-none (map-get? session-votes { session-id: session-id, voter: voter })) err-already-voted)
    
    ;; Prevent voting on own sessions
    (asserts! (not (is-eq voter (get developer session-data))) err-unauthorized)
    
    ;; Record vote
    (map-set session-votes
      { session-id: session-id, voter: voter }
      { voted-overkill: is-overkill }
    )
    
    ;; Update session vote counts
    (map-set deliberation-sessions
      { session-id: session-id }
      (merge session-data {
        votes-overkill: (if is-overkill 
          (+ (get votes-overkill session-data) u1)
          (get votes-overkill session-data)),
        votes-justified: (if (not is-overkill)
          (+ (get votes-justified session-data) u1)
          (get votes-justified session-data)),
        was-overkill: (> (get votes-overkill session-data) (get votes-justified session-data))
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get session details
(define-read-only (get-session (session-id uint))
  (map-get? deliberation-sessions { session-id: session-id })
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
  (map-get? developer-sessions { developer: developer })
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-sessions: (var-get session-counter),
    total-time-wasted-minutes: (var-get total-time-wasted),
    flexbox-choices: (var-get flexbox-count),
    grid-choices: (var-get grid-count),
    still-undecided: (var-get still-undecided-count)
  })
)

;; Calculate average deliberation time
(define-read-only (get-average-deliberation-time)
  (let
    (
      (total-sessions (var-get session-counter))
      (total-time (var-get total-time-wasted))
    )
    (if (> total-sessions u0)
      (ok (/ total-time total-sessions))
      (ok u0)
    )
  )
)

;; Check if user has voted on a session
(define-read-only (has-voted (session-id uint) (voter principal))
  (is-some (map-get? session-votes { session-id: session-id, voter: voter }))
)

;; Get voting results for a session
(define-read-only (get-vote-results (session-id uint))
  (match (map-get? deliberation-sessions { session-id: session-id })
    session-data (ok {
      votes-overkill: (get votes-overkill session-data),
      votes-justified: (get votes-justified session-data),
      consensus: (get was-overkill session-data)
    })
    err-not-found
  )
)

;; Get most popular choice
(define-read-only (get-most-popular-choice)
  (let
    (
      (flexbox (var-get flexbox-count))
      (grid (var-get grid-count))
    )
    (if (> flexbox grid)
      (ok "flexbox")
      (if (> grid flexbox)
        (ok "grid")
        (ok "tie")
      )
    )
  )
)

