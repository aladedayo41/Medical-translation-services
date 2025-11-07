;; Translation Coordinator Contract
;; Healthcare communication platform for medical interpretation services

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-rating (err u104))
(define-constant err-session-active (err u105))
(define-constant err-session-not-active (err u106))
(define-constant err-invalid-duration (err u107))
(define-constant err-interpreter-unavailable (err u108))
(define-constant err-invalid-credentials (err u109))

;; Data Variables
(define-data-var total-interpreters uint u0)
(define-data-var total-requests uint u0)
(define-data-var total-sessions uint u0)
(define-data-var platform-fee uint u50) ;; Fee in STX tokens

;; Interpreter Status
(define-constant status-pending u0)
(define-constant status-verified u1)
(define-constant status-active u2)
(define-constant status-suspended u3)

;; Session Status
(define-constant session-pending u0)
(define-constant session-in-progress u1)
(define-constant session-completed u2)
(define-constant session-cancelled u3)

;; Data Maps

;; Interpreter profiles with credentials
(define-map interpreters
  { interpreter-id: uint }
  {
    owner: principal,
    language-primary: (string-ascii 50),
    language-secondary: (string-ascii 50),
    credentials: (string-ascii 100),
    certification-date: uint,
    status: uint,
    total-sessions: uint,
    average-rating: uint,
    is-available: bool,
    hourly-rate: uint
  }
)

;; Service requests from healthcare providers
(define-map service-requests
  { request-id: uint }
  {
    requester: principal,
    language-required: (string-ascii 50),
    requested-duration: uint,
    urgency-level: uint,
    created-at: uint,
    assigned-interpreter: (optional uint),
    status: uint,
    special-requirements: (string-ascii 200)
  }
)

;; Active interpretation sessions
(define-map interpretation-sessions
  { session-id: uint }
  {
    request-id: uint,
    interpreter-id: uint,
    provider: principal,
    start-time: uint,
    end-time: uint,
    actual-duration: uint,
    status: uint,
    language: (string-ascii 50),
    session-notes: (string-ascii 300)
  }
)

;; Session ratings and feedback
(define-map session-ratings
  { session-id: uint }
  {
    rating: uint,
    accuracy-score: uint,
    professionalism-score: uint,
    timeliness-score: uint,
    rated-by: principal,
    feedback: (string-ascii 250),
    rated-at: uint
  }
)

;; Interpreter language proficiency
(define-map language-certifications
  { interpreter-id: uint, language: (string-ascii 50) }
  {
    proficiency-level: uint,
    certified: bool,
    certification-body: (string-ascii 100),
    expiry-date: uint
  }
)

;; Service usage tracking
(define-map usage-statistics
  { provider: principal }
  {
    total-requests: uint,
    total-sessions: uint,
    total-duration: uint,
    total-spent: uint,
    languages-used: (list 10 (string-ascii 50))
  }
)

;; Read-only functions

(define-read-only (get-interpreter (interpreter-id uint))
  (map-get? interpreters { interpreter-id: interpreter-id })
)

(define-read-only (get-service-request (request-id uint))
  (map-get? service-requests { request-id: request-id })
)

(define-read-only (get-session (session-id uint))
  (map-get? interpretation-sessions { session-id: session-id })
)

(define-read-only (get-session-rating (session-id uint))
  (map-get? session-ratings { session-id: session-id })
)

(define-read-only (get-language-certification (interpreter-id uint) (language (string-ascii 50)))
  (map-get? language-certifications { interpreter-id: interpreter-id, language: language })
)

(define-read-only (get-provider-statistics (provider principal))
  (map-get? usage-statistics { provider: provider })
)

(define-read-only (get-total-interpreters)
  (ok (var-get total-interpreters))
)

(define-read-only (get-total-requests)
  (ok (var-get total-requests))
)

(define-read-only (get-total-sessions)
  (ok (var-get total-sessions))
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee))
)

(define-read-only (is-interpreter-available (interpreter-id uint))
  (match (get-interpreter interpreter-id)
    interpreter (ok (get is-available interpreter))
    (err err-not-found)
  )
)

(define-read-only (get-interpreter-rating (interpreter-id uint))
  (match (get-interpreter interpreter-id)
    interpreter (ok (get average-rating interpreter))
    (err err-not-found)
  )
)

;; Public functions

;; Register a new interpreter
(define-public (register-interpreter 
  (language-primary (string-ascii 50))
  (language-secondary (string-ascii 50))
  (credentials (string-ascii 100))
  (hourly-rate uint))
  (let
    (
      (interpreter-id (+ (var-get total-interpreters) u1))
    )
    (asserts! (> (len language-primary) u0) (err err-invalid-credentials))
    (asserts! (> (len credentials) u0) (err err-invalid-credentials))
    (asserts! (> hourly-rate u0) (err err-invalid-credentials))
    
    (map-set interpreters
      { interpreter-id: interpreter-id }
      {
        owner: tx-sender,
        language-primary: language-primary,
        language-secondary: language-secondary,
        credentials: credentials,
        certification-date: block-height,
        status: status-pending,
        total-sessions: u0,
        average-rating: u0,
        is-available: true,
        hourly-rate: hourly-rate
      }
    )
    (var-set total-interpreters interpreter-id)
    (ok interpreter-id)
  )
)

;; Verify interpreter credentials (owner only)
(define-public (verify-interpreter (interpreter-id uint))
  (let
    (
      (interpreter (unwrap! (get-interpreter interpreter-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
    (map-set interpreters
      { interpreter-id: interpreter-id }
      (merge interpreter { status: status-verified })
    )
    (ok true)
  )
)

;; Add language certification for interpreter
(define-public (add-language-certification
  (interpreter-id uint)
  (language (string-ascii 50))
  (proficiency-level uint)
  (certification-body (string-ascii 100))
  (expiry-date uint))
  (let
    (
      (interpreter (unwrap! (get-interpreter interpreter-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get owner interpreter)) (err err-unauthorized))
    (asserts! (> (len language) u0) (err err-invalid-credentials))
    (asserts! (<= proficiency-level u5) (err err-invalid-credentials))
    
    (map-set language-certifications
      { interpreter-id: interpreter-id, language: language }
      {
        proficiency-level: proficiency-level,
        certified: true,
        certification-body: certification-body,
        expiry-date: expiry-date
      }
    )
    (ok true)
  )
)

;; Create a service request
(define-public (create-service-request
  (language-required (string-ascii 50))
  (requested-duration uint)
  (urgency-level uint)
  (special-requirements (string-ascii 200)))
  (let
    (
      (request-id (+ (var-get total-requests) u1))
    )
    (asserts! (> (len language-required) u0) (err err-invalid-credentials))
    (asserts! (> requested-duration u0) (err err-invalid-duration))
    (asserts! (<= urgency-level u5) (err err-invalid-credentials))
    
    (map-set service-requests
      { request-id: request-id }
      {
        requester: tx-sender,
        language-required: language-required,
        requested-duration: requested-duration,
        urgency-level: urgency-level,
        created-at: block-height,
        assigned-interpreter: none,
        status: session-pending,
        special-requirements: special-requirements
      }
    )
    (var-set total-requests request-id)
    (ok request-id)
  )
)

;; Assign interpreter to service request
(define-public (assign-interpreter (request-id uint) (interpreter-id uint))
  (let
    (
      (request (unwrap! (get-service-request request-id) (err err-not-found)))
      (interpreter (unwrap! (get-interpreter interpreter-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get requester request)) (err err-unauthorized))
    (asserts! (is-eq (get status interpreter) status-verified) (err err-invalid-credentials))
    (asserts! (get is-available interpreter) (err err-interpreter-unavailable))
    
    (map-set service-requests
      { request-id: request-id }
      (merge request { assigned-interpreter: (some interpreter-id) })
    )
    (ok true)
  )
)

;; Start an interpretation session
(define-public (start-session (request-id uint) (interpreter-id uint))
  (let
    (
      (request (unwrap! (get-service-request request-id) (err err-not-found)))
      (interpreter (unwrap! (get-interpreter interpreter-id) (err err-not-found)))
      (session-id (+ (var-get total-sessions) u1))
    )
    (asserts! (is-eq tx-sender (get owner interpreter)) (err err-unauthorized))
    (asserts! (is-eq (some interpreter-id) (get assigned-interpreter request)) (err err-unauthorized))
    (asserts! (get is-available interpreter) (err err-interpreter-unavailable))
    
    (map-set interpretation-sessions
      { session-id: session-id }
      {
        request-id: request-id,
        interpreter-id: interpreter-id,
        provider: (get requester request),
        start-time: block-height,
        end-time: u0,
        actual-duration: u0,
        status: session-in-progress,
        language: (get language-required request),
        session-notes: ""
      }
    )
    
    (map-set interpreters
      { interpreter-id: interpreter-id }
      (merge interpreter { is-available: false })
    )
    
    (var-set total-sessions session-id)
    (ok session-id)
  )
)

;; Complete an interpretation session
(define-public (complete-session (session-id uint) (session-notes (string-ascii 300)))
  (let
    (
      (session (unwrap! (get-session session-id) (err err-not-found)))
      (interpreter (unwrap! (get-interpreter (get interpreter-id session)) (err err-not-found)))
      (duration (- block-height (get start-time session)))
    )
    (asserts! (is-eq tx-sender (get owner interpreter)) (err err-unauthorized))
    (asserts! (is-eq (get status session) session-in-progress) (err err-session-not-active))
    
    (map-set interpretation-sessions
      { session-id: session-id }
      (merge session {
        end-time: block-height,
        actual-duration: duration,
        status: session-completed,
        session-notes: session-notes
      })
    )
    
    (map-set interpreters
      { interpreter-id: (get interpreter-id session) }
      (merge interpreter {
        is-available: true,
        total-sessions: (+ (get total-sessions interpreter) u1)
      })
    )
    
    (ok true)
  )
)

;; Rate a completed session
(define-public (rate-session
  (session-id uint)
  (rating uint)
  (accuracy-score uint)
  (professionalism-score uint)
  (timeliness-score uint)
  (feedback (string-ascii 250)))
  (let
    (
      (session (unwrap! (get-session session-id) (err err-not-found)))
      (interpreter (unwrap! (get-interpreter (get interpreter-id session)) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get provider session)) (err err-unauthorized))
    (asserts! (is-eq (get status session) session-completed) (err err-session-not-active))
    (asserts! (and (>= rating u1) (<= rating u5)) (err err-invalid-rating))
    (asserts! (and (>= accuracy-score u1) (<= accuracy-score u5)) (err err-invalid-rating))
    (asserts! (and (>= professionalism-score u1) (<= professionalism-score u5)) (err err-invalid-rating))
    (asserts! (and (>= timeliness-score u1) (<= timeliness-score u5)) (err err-invalid-rating))
    
    (map-set session-ratings
      { session-id: session-id }
      {
        rating: rating,
        accuracy-score: accuracy-score,
        professionalism-score: professionalism-score,
        timeliness-score: timeliness-score,
        rated-by: tx-sender,
        feedback: feedback,
        rated-at: block-height
      }
    )
    
    ;; Update interpreter average rating
    (let
      (
        (sessions-count (get total-sessions interpreter))
        (current-avg (get average-rating interpreter))
        (new-avg (/ (+ (* current-avg sessions-count) rating) (+ sessions-count u1)))
      )
      (map-set interpreters
        { interpreter-id: (get interpreter-id session) }
        (merge interpreter { average-rating: new-avg })
      )
    )
    
    (ok true)
  )
)

;; Update interpreter availability
(define-public (update-availability (interpreter-id uint) (available bool))
  (let
    (
      (interpreter (unwrap! (get-interpreter interpreter-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get owner interpreter)) (err err-unauthorized))
    (map-set interpreters
      { interpreter-id: interpreter-id }
      (merge interpreter { is-available: available })
    )
    (ok true)
  )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
    (var-set platform-fee new-fee)
    (ok true)
  )
)

;; Track provider usage statistics
(define-public (update-provider-statistics (provider principal) (duration uint) (cost uint) (language (string-ascii 50)))
  (ok
    (match (get-provider-statistics provider)
      stats
        (map-set usage-statistics
          { provider: provider }
          {
            total-requests: (+ (get total-requests stats) u1),
            total-sessions: (+ (get total-sessions stats) u1),
            total-duration: (+ (get total-duration stats) duration),
            total-spent: (+ (get total-spent stats) cost),
            languages-used: (unwrap-panic (as-max-len? (append (get languages-used stats) language) u10))
          }
        )
      (map-set usage-statistics
        { provider: provider }
        {
          total-requests: u1,
          total-sessions: u1,
          total-duration: duration,
          total-spent: cost,
          languages-used: (list language)
        }
      )
    )
  )
)

