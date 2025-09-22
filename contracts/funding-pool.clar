;; SciFund Funding Pool Contract
;; This contract manages the overall funding pool, treasury, contributor rewards, and platform sustainability
;; Built to complement the research funding contract for comprehensive funding ecosystem

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-POOL-NOT-INITIALIZED (err u201))
(define-constant ERR-INSUFFICIENT-POOL-BALANCE (err u202))
(define-constant ERR-INVALID-AMOUNT (err u203))
(define-constant ERR-ALLOCATION-FAILED (err u204))
(define-constant ERR-REWARD-CLAIMED (err u205))
(define-constant ERR-INVALID-PERIOD (err u206))
(define-constant ERR-NO-REWARDS-AVAILABLE (err u207))
(define-constant ERR-MINIMUM-CONTRIBUTION (err u208))
(define-constant ERR-POOL-SUSPENDED (err u209))

;; Pool configuration constants
(define-constant REWARD-RATE u500) ;; 5% reward rate (500 basis points)
(define-constant BASIS-POINTS u10000)
(define-constant MIN-POOL-CONTRIBUTION u1000000) ;; 1 STX minimum contribution
(define-constant GOVERNANCE-THRESHOLD u5000000) ;; 5 STX threshold for governance participation
(define-constant REWARD-PERIOD u144) ;; Blocks in a day (approximately)

;; Pool status constants
(define-constant POOL-ACTIVE u1)
(define-constant POOL-SUSPENDED u2)
(define-constant POOL-EMERGENCY u3)

;; Data Variables
(define-data-var pool-initialized bool false)
(define-data-var total-pool-balance uint u0)
(define-data-var total-allocated-funds uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var pool-status uint POOL-ACTIVE)
(define-data-var current-reward-period uint u0)
(define-data-var next-allocation-id uint u1)
(define-data-var governance-proposals uint u0)

;; Data Maps

;; Pool deposits and contributor information
(define-map pool-deposits
  { contributor: principal }
  {
    total-deposited: uint,
    last-deposit-block: uint,
    reward-points: uint,
    rewards-claimed: uint,
    governance-weight: uint
  }
)

;; Fund allocation records
(define-map fund-allocations
  { allocation-id: uint }
  {
    recipient: principal,
    amount: uint,
    purpose: (string-ascii 200),
    allocated-at: uint,
    approved-by: principal,
    allocation-type: uint, ;; 1=research, 2=platform, 3=governance
    status: uint ;; 1=pending, 2=completed, 3=cancelled
  }
)

;; Reward distribution tracking
(define-map reward-distributions
  { period: uint, contributor: principal }
  {
    amount: uint,
    claimed: bool,
    claim-block: (optional uint)
  }
)

;; Pool statistics by period
(define-map pool-period-stats
  { period: uint }
  {
    total-deposits: uint,
    total-allocations: uint,
    total-rewards: uint,
    active-contributors: uint,
    average-contribution: uint
  }
)

;; Governance proposals
(define-map governance-proposals-map
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 300),
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    voting-ends: uint,
    executed: bool,
    proposal-type: uint ;; 1=parameter, 2=allocation, 3=emergency
  }
)

;; Proposal voting records
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote-weight: uint,
    vote-choice: bool, ;; true=for, false=against
    voted-at: uint
  }
)

;; Public Functions

;; Initialize the funding pool
(define-public (initialize-pool (initial-deposit uint))
  (begin
    (asserts! (not (var-get pool-initialized)) ERR-POOL-NOT-INITIALIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (>= initial-deposit MIN-POOL-CONTRIBUTION) ERR-MINIMUM-CONTRIBUTION)
    
    ;; Transfer initial deposit to pool
    (try! (stx-transfer? initial-deposit tx-sender (as-contract tx-sender)))
    
    ;; Set initial pool state
    (var-set pool-initialized true)
    (var-set total-pool-balance initial-deposit)
    (var-set current-reward-period u1)
    
    ;; Record owner's initial deposit
    (map-set pool-deposits
      { contributor: tx-sender }
      {
        total-deposited: initial-deposit,
        last-deposit-block: burn-block-height,
        reward-points: (calculate-reward-points initial-deposit burn-block-height),
        rewards-claimed: u0,
        governance-weight: (calculate-governance-weight initial-deposit)
      }
    )
    
    ;; Initialize first period stats
    (map-set pool-period-stats
      { period: u1 }
      {
        total-deposits: initial-deposit,
        total-allocations: u0,
        total-rewards: u0,
        active-contributors: u1,
        average-contribution: initial-deposit
      }
    )
    
    (ok true)
  )
)

;; Deposit funds to the pool
(define-public (deposit-to-pool (amount uint))
  (begin
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (is-eq (var-get pool-status) POOL-ACTIVE) ERR-POOL-SUSPENDED)
    (asserts! (>= amount MIN-POOL-CONTRIBUTION) ERR-MINIMUM-CONTRIBUTION)
    
    ;; Transfer funds to pool
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (let
      (
        (current-period (var-get current-reward-period))
        (existing-deposit (default-to { total-deposited: u0, last-deposit-block: u0, reward-points: u0, rewards-claimed: u0, governance-weight: u0 }
                                     (map-get? pool-deposits { contributor: tx-sender })))
        (current-stats (default-to { total-deposits: u0, total-allocations: u0, total-rewards: u0, active-contributors: u0, average-contribution: u0 }
                                  (map-get? pool-period-stats { period: current-period })))
      )
      ;; Update pool balance
      (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
      
      ;; Update contributor record
      (map-set pool-deposits
        { contributor: tx-sender }
        {
          total-deposited: (+ (get total-deposited existing-deposit) amount),
          last-deposit-block: burn-block-height,
          reward-points: (+ (get reward-points existing-deposit) (calculate-reward-points amount burn-block-height)),
          rewards-claimed: (get rewards-claimed existing-deposit),
          governance-weight: (calculate-governance-weight (+ (get total-deposited existing-deposit) amount))
        }
      )
      
      ;; Update period statistics
      (let
        (
          (new-total-deposits (+ (get total-deposits current-stats) amount))
          (new-contributor-count (if (is-eq (get total-deposited existing-deposit) u0)
                                   (+ (get active-contributors current-stats) u1)
                                   (get active-contributors current-stats)))
        )
        (map-set pool-period-stats
          { period: current-period }
          {
            total-deposits: new-total-deposits,
            total-allocations: (get total-allocations current-stats),
            total-rewards: (get total-rewards current-stats),
            active-contributors: new-contributor-count,
            average-contribution: (if (> new-contributor-count u0) (/ new-total-deposits new-contributor-count) u0)
          }
        )
      )
      
      (ok amount)
    )
  )
)

;; Allocate pool funds to research projects or platform operations
(define-public (allocate-pool-funds (recipient principal) (amount uint) (purpose (string-ascii 200)) (allocation-type uint))
  (begin
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= amount (var-get total-pool-balance)) ERR-INSUFFICIENT-POOL-BALANCE)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (let
      (
        (allocation-id (var-get next-allocation-id))
        (current-time burn-block-height)
      )
      ;; Transfer funds to recipient
      (try! (as-contract (stx-transfer? amount tx-sender recipient)))
      
      ;; Record allocation
      (map-set fund-allocations
        { allocation-id: allocation-id }
        {
          recipient: recipient,
          amount: amount,
          purpose: purpose,
          allocated-at: current-time,
          approved-by: tx-sender,
          allocation-type: allocation-type,
          status: u2 ;; completed
        }
      )
      
      ;; Update pool balances
      (var-set total-pool-balance (- (var-get total-pool-balance) amount))
      (var-set total-allocated-funds (+ (var-get total-allocated-funds) amount))
      (var-set next-allocation-id (+ allocation-id u1))
      
      ;; Update period statistics
      (let
        (
          (current-period (var-get current-reward-period))
          (current-stats (default-to { total-deposits: u0, total-allocations: u0, total-rewards: u0, active-contributors: u0, average-contribution: u0 }
                                    (map-get? pool-period-stats { period: current-period })))
        )
        (map-set pool-period-stats
          { period: current-period }
          {
            total-deposits: (get total-deposits current-stats),
            total-allocations: (+ (get total-allocations current-stats) amount),
            total-rewards: (get total-rewards current-stats),
            active-contributors: (get active-contributors current-stats),
            average-contribution: (get average-contribution current-stats)
          }
        )
      )
      
      (ok allocation-id)
    )
  )
)

;; Distribute rewards to contributors based on their contribution and time-based points
(define-public (distribute-period-rewards (period uint))
  (begin
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (< period (var-get current-reward-period)) ERR-INVALID-PERIOD)
    
    ;; Calculate total reward pool for the period (5% of period deposits)
    (let
      (
        (period-stats (unwrap! (map-get? pool-period-stats { period: period }) ERR-INVALID-PERIOD))
        (reward-pool-size (/ (* (get total-deposits period-stats) REWARD-RATE) BASIS-POINTS))
      )
      (asserts! (> reward-pool-size u0) ERR-NO-REWARDS-AVAILABLE)
      
      ;; Update period stats with reward distribution
      (map-set pool-period-stats
        { period: period }
        (merge period-stats { total-rewards: reward-pool-size })
      )
      
      ;; Update global statistics
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-pool-size))
      
      (ok reward-pool-size)
    )
  )
)

;; Claim rewards for a specific period
(define-public (claim-rewards (period uint))
  (let
    (
      (contributor-deposit (unwrap! (map-get? pool-deposits { contributor: tx-sender }) ERR-UNAUTHORIZED))
      (existing-reward (map-get? reward-distributions { period: period, contributor: tx-sender }))
    )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> (get total-deposited contributor-deposit) u0) ERR-UNAUTHORIZED)
    
    ;; Check if reward already claimed
    (match existing-reward
      reward-info (asserts! (not (get claimed reward-info)) ERR-REWARD-CLAIMED)
      true ;; No existing reward record, proceed
    )
    
    ;; Calculate contributor's reward based on their contribution ratio
    (let
      (
        (period-stats (unwrap! (map-get? pool-period-stats { period: period }) ERR-INVALID-PERIOD))
        (contributor-reward (calculate-contributor-reward 
                           (get reward-points contributor-deposit) 
                           (get total-deposits period-stats) 
                           (get total-rewards period-stats)))
      )
      (asserts! (> contributor-reward u0) ERR-NO-REWARDS-AVAILABLE)
      
      ;; Transfer reward to contributor
      (try! (as-contract (stx-transfer? contributor-reward tx-sender tx-sender)))
      
      ;; Record reward claim
      (map-set reward-distributions
        { period: period, contributor: tx-sender }
        {
          amount: contributor-reward,
          claimed: true,
          claim-block: (some burn-block-height)
        }
      )
      
      ;; Update contributor stats
      (map-set pool-deposits
        { contributor: tx-sender }
        (merge contributor-deposit { rewards-claimed: (+ (get rewards-claimed contributor-deposit) contributor-reward) })
      )
      
      (ok contributor-reward)
    )
  )
)

;; Update pool configuration settings
(define-public (update-pool-settings (new-status uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= new-status POOL-EMERGENCY) ERR-INVALID-AMOUNT)
    
    (var-set pool-status new-status)
    
    ;; If moving to new period, increment period counter
    (if (is-eq new-status POOL-ACTIVE)
      (var-set current-reward-period (+ (var-get current-reward-period) u1))
      true
    )
    
    (ok true)
  )
)

;; Emergency withdrawal function (only for contract owner)
(define-public (emergency-withdraw (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-eq (var-get pool-status) POOL-EMERGENCY) ERR-UNAUTHORIZED)
    (asserts! (<= amount (var-get total-pool-balance)) ERR-INSUFFICIENT-POOL-BALANCE)
    
    ;; Transfer funds to specified recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update pool balance
    (var-set total-pool-balance (- (var-get total-pool-balance) amount))
    
    (ok amount)
  )
)

;; Helper Functions

;; Calculate reward points based on amount and time factor
(define-private (calculate-reward-points (amount uint) (deposit-block uint))
  (let
    (
      (time-factor (if (> burn-block-height deposit-block) (- burn-block-height deposit-block) u1))
      (base-points (/ (* amount u100) u1000000)) ;; Base points per STX
    )
    (+ base-points (/ (* time-factor u10) REWARD-PERIOD))
  )
)

;; Calculate governance weight based on total contribution
(define-private (calculate-governance-weight (total-contribution uint))
  (if (>= total-contribution GOVERNANCE-THRESHOLD)
    (/ (* total-contribution u100) GOVERNANCE-THRESHOLD)
    u0
  )
)

;; Calculate individual contributor reward
(define-private (calculate-contributor-reward (reward-points uint) (period-total-deposits uint) (period-total-rewards uint))
  (if (and (> reward-points u0) (> period-total-deposits u0))
    (/ (* reward-points period-total-rewards) period-total-deposits)
    u0
  )
)

;; Read-Only Functions

;; Get pool status and basic information
(define-read-only (get-pool-info)
  {
    initialized: (var-get pool-initialized),
    total-balance: (var-get total-pool-balance),
    total-allocated: (var-get total-allocated-funds),
    total-rewards: (var-get total-rewards-distributed),
    status: (var-get pool-status),
    current-period: (var-get current-reward-period)
  }
)

;; Get contributor's deposit information
(define-read-only (get-contributor-info (contributor principal))
  (map-get? pool-deposits { contributor: contributor })
)

;; Get allocation details
(define-read-only (get-allocation-details (allocation-id uint))
  (map-get? fund-allocations { allocation-id: allocation-id })
)

;; Get period statistics
(define-read-only (get-period-stats (period uint))
  (map-get? pool-period-stats { period: period })
)

;; Get reward information for contributor and period
(define-read-only (get-reward-info (period uint) (contributor principal))
  (map-get? reward-distributions { period: period, contributor: contributor })
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; Get comprehensive pool statistics
(define-read-only (get-pool-statistics)
  {
    total-balance: (var-get total-pool-balance),
    total-allocated: (var-get total-allocated-funds),
    total-rewards: (var-get total-rewards-distributed),
    allocation-count: (- (var-get next-allocation-id) u1),
    current-period: (var-get current-reward-period),
    pool-status: (var-get pool-status),
    governance-proposals: (var-get governance-proposals)
  }
)


