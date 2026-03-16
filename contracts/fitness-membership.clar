;; Fitness Pass NFT - Token-Gated Community Fitness Centers
;; A comprehensive membership system using NFTs for gym and fitness class access

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-exists (err u102))
(define-constant err-token-not-found (err u103))
(define-constant err-invalid-tier (err u104))
(define-constant err-class-full (err u105))
(define-constant err-class-not-found (err u106))
(define-constant err-already-booked (err u107))
(define-constant err-not-authorized (err u108))
(define-constant err-membership-expired (err u109))
(define-constant err-insufficient-tier (err u110))
(define-constant err-contract-paused (err u111))
(define-constant err-invalid-capacity (err u112))
(define-constant err-booking-not-found (err u113))
(define-constant err-past-expiry (err u114))

;; Membership tier constants
(define-constant tier-basic u1)
(define-constant tier-premium u2)
(define-constant tier-elite u3)

;; Data Variables
(define-data-var token-id-nonce uint u0)
(define-data-var class-id-nonce uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-members uint u0)
(define-data-var total-checkins uint u0)

;; Data Maps

;; NFT ownership tracking
(define-map token-owners uint principal)
(define-map owner-tokens principal uint)

;; Membership details
(define-map memberships
  uint
  {
    owner: principal,
    tier: uint,
    expiry-block: uint,
    active: bool,
    total-checkins: uint,
    member-since: uint
  }
)

;; Member profile information
(define-map member-profiles
  principal
  {
    name: (string-ascii 50),
    email: (string-ascii 100),
    joined-block: uint,
    total-bookings: uint
  }
)

;; Fitness class definitions
(define-map fitness-classes
  uint
  {
    name: (string-ascii 50),
    instructor: (string-ascii 50),
    capacity: uint,
    booked-count: uint,
    required-tier: uint,
    schedule-block: uint,
    duration-blocks: uint,
    active: bool
  }
)

;; Class bookings tracking
(define-map class-bookings
  { class-id: uint, member: principal }
  {
    token-id: uint,
    booked-at: uint,
    checked-in: bool
  }
)

;; Check-in history
(define-map checkin-log
  { token-id: uint, checkin-number: uint }
  {
    timestamp: uint,
    facility-area: (string-ascii 30)
  }
)

;; Facility access tracking
(define-map facility-access
  (string-ascii 30)
  {
    required-tier: uint,
    capacity: uint,
    current-occupancy: uint
  }
)

;; Private Functions

(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-token-owner (token-id uint) (user principal))
  (is-eq (some user) (map-get? token-owners token-id))
)

(define-private (is-valid-tier (tier uint))
  (and (>= tier tier-basic) (<= tier tier-elite))
)

(define-private (has-sufficient-tier (user-tier uint) (required-tier uint))
  (>= user-tier required-tier)
)

(define-private (is-membership-active (token-id uint))
  (match (map-get? memberships token-id)
    membership (and 
      (get active membership)
      (>= (get expiry-block membership) stacks-block-height)
    )
    false
  )
)

;; Read-only Functions

(define-read-only (get-contract-paused)
  (var-get contract-paused)
)

(define-read-only (get-total-members)
  (var-get total-members)
)

(define-read-only (get-total-checkins)
  (var-get total-checkins)
)

(define-read-only (get-token-owner (token-id uint))
  (ok (map-get? token-owners token-id))
)

(define-read-only (get-owner-token (owner principal))
  (ok (map-get? owner-tokens owner))
)

(define-read-only (get-membership-details (token-id uint))
  (ok (map-get? memberships token-id))
)

(define-read-only (get-member-profile (member principal))
  (ok (map-get? member-profiles member))
)

(define-read-only (get-fitness-class (class-id uint))
  (ok (map-get? fitness-classes class-id))
)

(define-read-only (get-class-booking (class-id uint) (member principal))
  (ok (map-get? class-bookings { class-id: class-id, member: member }))
)

(define-read-only (get-facility-info (facility (string-ascii 30)))
  (ok (map-get? facility-access facility))
)

(define-read-only (get-checkin-record (token-id uint) (checkin-number uint))
  (ok (map-get? checkin-log { token-id: token-id, checkin-number: checkin-number }))
)

(define-read-only (check-access-eligibility (token-id uint) (required-tier uint))
  (match (map-get? memberships token-id)
    membership
      (ok {
        eligible: (and
          (get active membership)
          (>= (get expiry-block membership) stacks-block-height)
          (>= (get tier membership) required-tier)
        ),
        current-tier: (get tier membership),
        expires: (get expiry-block membership)
      })
    (err err-token-not-found)
  )
)

;; Public Functions - Membership Management

(define-public (mint-membership (recipient principal) (tier uint) (expiry-blocks uint) (name (string-ascii 50)) (email (string-ascii 100)))
  (let
    (
      (new-token-id (+ (var-get token-id-nonce) u1))
      (expiry-block (+ stacks-block-height expiry-blocks))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (is-none (map-get? owner-tokens recipient)) err-token-exists)

    ;; Create membership
    (map-set token-owners new-token-id recipient)
    (map-set owner-tokens recipient new-token-id)
    (map-set memberships new-token-id {
      owner: recipient,
      tier: tier,
      expiry-block: expiry-block,
      active: true,
      total-checkins: u0,
      member-since: stacks-block-height
    })

    ;; Create member profile
    (map-set member-profiles recipient {
      name: name,
      email: email,
      joined-block: stacks-block-height,
      total-bookings: u0
    })

    (var-set token-id-nonce new-token-id)
    (var-set total-members (+ (var-get total-members) u1))
    (ok new-token-id)
  )
)

(define-public (transfer-membership (token-id uint) (new-owner principal))
  (let
    (
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (is-none (map-get? owner-tokens new-owner)) err-token-exists)

    (map-delete owner-tokens tx-sender)
    (map-set token-owners token-id new-owner)
    (map-set owner-tokens new-owner token-id)
    (map-set memberships token-id (merge membership-data { owner: new-owner }))
    (ok true)
  )
)

(define-public (upgrade-membership-tier (token-id uint) (new-tier uint))
  (let
    (
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-valid-tier new-tier) err-invalid-tier)

    (map-set memberships token-id (merge membership-data { tier: new-tier }))
    (ok true)
  )
)

(define-public (renew-membership (token-id uint) (additional-blocks uint))
  (let
    (
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
      (current-expiry (get expiry-block membership-data))
      (new-expiry (+ current-expiry additional-blocks))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-contract-paused)

    (map-set memberships token-id (merge membership-data { expiry-block: new-expiry }))
    (ok new-expiry)
  )
)

(define-public (deactivate-membership (token-id uint))
  (let
    (
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
    )
    (asserts! (is-owner) err-owner-only)

    (map-set memberships token-id (merge membership-data { active: false }))
    (ok true)
  )
)

(define-public (reactivate-membership (token-id uint))
  (let
    (
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (>= (get expiry-block membership-data) stacks-block-height) err-membership-expired)

    (map-set memberships token-id (merge membership-data { active: true }))
    (ok true)
  )
)

;; Public Functions - Facility Access

(define-public (checkin-facility (token-id uint) (facility (string-ascii 30)))
  (let
    (
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
      (facility-info (unwrap! (map-get? facility-access facility) err-not-authorized))
      (member-tier (get tier membership-data))
      (required-tier (get required-tier facility-info))
      (new-checkin-count (+ (get total-checkins membership-data) u1))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (is-membership-active token-id) err-membership-expired)
    (asserts! (has-sufficient-tier member-tier required-tier) err-insufficient-tier)

    ;; Record check-in
    (map-set checkin-log
      { token-id: token-id, checkin-number: new-checkin-count }
      {
        timestamp: stacks-block-height,
        facility-area: facility
      }
    )

    ;; Update membership check-in count
    (map-set memberships token-id (merge membership-data { total-checkins: new-checkin-count }))
    (var-set total-checkins (+ (var-get total-checkins) u1))

    (ok new-checkin-count)
  )
)

(define-public (setup-facility (facility (string-ascii 30)) (required-tier uint) (capacity uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (is-valid-tier required-tier) err-invalid-tier)
    (asserts! (> capacity u0) err-invalid-capacity)

    (map-set facility-access facility {
      required-tier: required-tier,
      capacity: capacity,
      current-occupancy: u0
    })
    (ok true)
  )
)

;; Public Functions - Class Management

(define-public (create-fitness-class 
  (name (string-ascii 50))
  (instructor (string-ascii 50))
  (capacity uint)
  (required-tier uint)
  (schedule-blocks-ahead uint)
  (duration-blocks uint)
)
  (let
    (
      (new-class-id (+ (var-get class-id-nonce) u1))
      (schedule-block (+ stacks-block-height schedule-blocks-ahead))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-valid-tier required-tier) err-invalid-tier)
    (asserts! (> capacity u0) err-invalid-capacity)

    (map-set fitness-classes new-class-id {
      name: name,
      instructor: instructor,
      capacity: capacity,
      booked-count: u0,
      required-tier: required-tier,
      schedule-block: schedule-block,
      duration-blocks: duration-blocks,
      active: true
    })

    (var-set class-id-nonce new-class-id)
    (ok new-class-id)
  )
)

(define-public (book-class (class-id uint) (token-id uint))
  (let
    (
      (class-info (unwrap! (map-get? fitness-classes class-id) err-class-not-found))
      (membership-data (unwrap! (map-get? memberships token-id) err-token-not-found))
      (member-tier (get tier membership-data))
      (required-tier (get required-tier class-info))
      (current-bookings (get booked-count class-info))
      (max-capacity (get capacity class-info))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-token-owner token-id tx-sender) err-not-token-owner)
    (asserts! (is-membership-active token-id) err-membership-expired)
    (asserts! (is-none (map-get? class-bookings { class-id: class-id, member: tx-sender })) err-already-booked)
    (asserts! (get active class-info) err-class-not-found)
    (asserts! (< current-bookings max-capacity) err-class-full)
    (asserts! (has-sufficient-tier member-tier required-tier) err-insufficient-tier)

    ;; Create booking
    (map-set class-bookings
      { class-id: class-id, member: tx-sender }
      {
        token-id: token-id,
        booked-at: stacks-block-height,
        checked-in: false
      }
    )

    ;; Update class booking count
    (map-set fitness-classes class-id
      (merge class-info { booked-count: (+ current-bookings u1) })
    )

    ;; Update member profile
    (match (map-get? member-profiles tx-sender)
      profile
        (map-set member-profiles tx-sender
          (merge profile { total-bookings: (+ (get total-bookings profile) u1) })
        )
      true
    )

    (ok true)
  )
)

(define-public (cancel-class-booking (class-id uint))
  (let
    (
      (booking (unwrap! (map-get? class-bookings { class-id: class-id, member: tx-sender }) err-booking-not-found))
      (class-info (unwrap! (map-get? fitness-classes class-id) err-class-not-found))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)

    (map-delete class-bookings { class-id: class-id, member: tx-sender })
    (map-set fitness-classes class-id
      (merge class-info { booked-count: (- (get booked-count class-info) u1) })
    )
    (ok true)
  )
)

(define-public (checkin-class (class-id uint))
  (let
    (
      (booking (unwrap! (map-get? class-bookings { class-id: class-id, member: tx-sender }) err-booking-not-found))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)

    (map-set class-bookings
      { class-id: class-id, member: tx-sender }
      (merge booking { checked-in: true })
    )
    (ok true)
  )
)

(define-public (cancel-fitness-class (class-id uint))
  (let
    (
      (class-info (unwrap! (map-get? fitness-classes class-id) err-class-not-found))
    )
    (asserts! (is-owner) err-owner-only)

    (map-set fitness-classes class-id (merge class-info { active: false }))
    (ok true)
  )
)

;; Administrative Functions

(define-public (pause-contract)
  (begin
    (asserts! (is-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-public (update-member-profile (name (string-ascii 50)) (email (string-ascii 100)))
  (let
    (
      (profile (unwrap! (map-get? member-profiles tx-sender) err-not-authorized))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)

    (map-set member-profiles tx-sender (merge profile { name: name, email: email }))
    (ok true)
  )
)

;; title: fitness-membership
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

