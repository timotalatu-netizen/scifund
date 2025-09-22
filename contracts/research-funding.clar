;; SciFund Research Funding Contract
;; This contract manages research project creation, funding campaigns, and milestone-based fund distribution
;; Built for transparent academic research funding on the Stacks blockchain

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-PROJECT-FUNDED (err u103))
(define-constant ERR-PROJECT-INACTIVE (err u104))
(define-constant ERR-MILESTONE-NOT-FOUND (err u105))
(define-constant ERR-MILESTONE-COMPLETED (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-PROJECT-NOT-FUNDED (err u108))
(define-constant ERR-INVALID-MILESTONE (err u109))
(define-constant ERR-WITHDRAWAL-FAILED (err u110))

;; Platform fee (2.5%)
(define-constant PLATFORM-FEE u250) ;; 250 basis points = 2.5%
(define-constant BASIS-POINTS u10000)

;; Data Variables
(define-data-var next-project-id uint u1)
(define-data-var total-projects-created uint u0)
(define-data-var total-funding-raised uint u0)
(define-data-var platform-fee-collected uint u0)

;; Project status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-FUNDED u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)

;; Data Maps
(define-map projects
  { project-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    researcher: principal,
    funding-goal: uint,
    current-funding: uint,
    milestone-count: uint,
    completed-milestones: uint,
    status: uint,
    created-at: uint,
    deadline: uint,
    category: (string-ascii 50)
  }
)

(define-map project-milestones
  { project-id: uint, milestone-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 300),
    target-amount: uint,
    completed: bool,
    completion-date: (optional uint)
  }
)

(define-map contributions
  { project-id: uint, contributor: principal }
  {
    amount: uint,
    contribution-date: uint,
    reward-claimed: bool
  }
)

(define-map contributor-stats
  { contributor: principal }
  {
    total-contributed: uint,
    projects-supported: uint,
    rewards-earned: uint
  }
)

(define-map researcher-profiles
  { researcher: principal }
  {
    name: (string-ascii 100),
    institution: (string-ascii 100),
    research-areas: (string-ascii 200),
    total-raised: uint,
    projects-created: uint,
    success-rate: uint
  }
)

;; Public Functions

;; Create a new research project
(define-public (create-research-project
    (title (string-ascii 100))
    (description (string-ascii 500))
    (funding-goal uint)
    (milestone-count uint)
    (deadline uint)
    (category (string-ascii 50))
  )
  (let
    (
      (project-id (var-get next-project-id))
      (current-time burn-block-height)
    )
    (asserts! (> funding-goal u0) ERR-INVALID-AMOUNT)
    (asserts! (> milestone-count u0) ERR-INVALID-MILESTONE)
    (asserts! (> deadline current-time) ERR-INVALID-AMOUNT)
    
    ;; Create the project
    (map-set projects
      { project-id: project-id }
      {
        title: title,
        description: description,
        researcher: tx-sender,
        funding-goal: funding-goal,
        current-funding: u0,
        milestone-count: milestone-count,
        completed-milestones: u0,
        status: STATUS-ACTIVE,
        created-at: current-time,
        deadline: deadline,
        category: category
      }
    )
    
    ;; Update counters
    (var-set next-project-id (+ project-id u1))
    (var-set total-projects-created (+ (var-get total-projects-created) u1))
    
    ;; Update researcher profile
    (update-researcher-profile tx-sender u0 u1)
    
    (ok project-id)
  )
)

;; Add milestones to a project
(define-public (add-project-milestone
    (project-id uint)
    (milestone-id uint)
    (title (string-ascii 100))
    (description (string-ascii 300))
    (target-amount uint)
  )
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
    )
    (asserts! (is-eq (get researcher project) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> target-amount u0) ERR-INVALID-AMOUNT)
    
    (map-set project-milestones
      { project-id: project-id, milestone-id: milestone-id }
      {
        title: title,
        description: description,
        target-amount: target-amount,
        completed: false,
        completion-date: none
      }
    )
    
    (ok true)
  )
)

;; Contribute to a research project
(define-public (contribute-to-project (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
      (current-time burn-block-height)
      (existing-contribution (default-to { amount: u0, contribution-date: u0, reward-claimed: false }
                                         (map-get? contributions { project-id: project-id, contributor: tx-sender })))
    )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-PROJECT-INACTIVE)
    (asserts! (< current-time (get deadline project)) ERR-PROJECT-INACTIVE)
    (asserts! (< (get current-funding project) (get funding-goal project)) ERR-PROJECT-FUNDED)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Calculate platform fee
    (let
      (
        (fee-amount (/ (* amount PLATFORM-FEE) BASIS-POINTS))
        (net-contribution (- amount fee-amount))
        (new-total (+ (get current-funding project) net-contribution))
      )
      ;; Update project funding
      (map-set projects
        { project-id: project-id }
        (merge project { current-funding: new-total })
      )
      
      ;; Record contribution
      (map-set contributions
        { project-id: project-id, contributor: tx-sender }
        {
          amount: (+ (get amount existing-contribution) amount),
          contribution-date: current-time,
          reward-claimed: false
        }
      )
      
      ;; Update contributor stats
      (update-contributor-stats tx-sender amount)
      
      ;; Update platform statistics
      (var-set total-funding-raised (+ (var-get total-funding-raised) net-contribution))
      (var-set platform-fee-collected (+ (var-get platform-fee-collected) fee-amount))
      
      ;; Check if project is fully funded
      (if (>= new-total (get funding-goal project))
        (begin
          (map-set projects
            { project-id: project-id }
            (merge project { status: STATUS-FUNDED, current-funding: new-total })
          )
          (update-researcher-profile (get researcher project) net-contribution u0)
        )
        true
      )
      
      (ok net-contribution)
    )
  )
)

;; Complete a milestone
(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
      (milestone (unwrap! (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
      (current-time burn-block-height)
    )
    (asserts! (is-eq (get researcher project) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status project) STATUS-FUNDED) ERR-PROJECT-NOT-FUNDED)
    (asserts! (not (get completed milestone)) ERR-MILESTONE-COMPLETED)
    
    ;; Mark milestone as completed
    (map-set project-milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { completed: true, completion-date: (some current-time) })
    )
    
    ;; Update project completed milestones
    (let
      (
        (new-completed-count (+ (get completed-milestones project) u1))
      )
      (map-set projects
        { project-id: project-id }
        (merge project { completed-milestones: new-completed-count })
      )
      
      ;; Check if all milestones are completed
      (if (is-eq new-completed-count (get milestone-count project))
        (map-set projects
          { project-id: project-id }
          (merge project { status: STATUS-COMPLETED, completed-milestones: new-completed-count })
        )
        true
      )
    )
    
    (ok true)
  )
)

;; Withdraw funds after milestone completion
(define-public (withdraw-milestone-funds (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
      (milestone (unwrap! (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id }) ERR-MILESTONE-NOT-FOUND))
    )
    (asserts! (is-eq (get researcher project) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (get completed milestone) ERR-MILESTONE-COMPLETED)
    
    ;; Calculate withdrawal amount based on milestone target
    (let
      (
        (withdrawal-amount (get target-amount milestone))
      )
      (asserts! (<= withdrawal-amount (get current-funding project)) ERR-INSUFFICIENT-FUNDS)
      
      ;; Transfer funds to researcher
      (try! (as-contract (stx-transfer? withdrawal-amount tx-sender (get researcher project))))
      
      ;; Update project current funding
      (map-set projects
        { project-id: project-id }
        (merge project { current-funding: (- (get current-funding project) withdrawal-amount) })
      )
      
      (ok withdrawal-amount)
    )
  )
)

;; Update project status
(define-public (update-project-status (project-id uint) (new-status uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
    )
    (asserts! (is-eq (get researcher project) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (<= new-status STATUS-CANCELLED) ERR-INVALID-AMOUNT)
    
    (map-set projects
      { project-id: project-id }
      (merge project { status: new-status })
    )
    
    (ok true)
  )
)

;; Helper Functions

;; Update contributor statistics
(define-private (update-contributor-stats (contributor principal) (amount uint))
  (let
    (
      (existing-stats (default-to { total-contributed: u0, projects-supported: u0, rewards-earned: u0 }
                                  (map-get? contributor-stats { contributor: contributor })))
    )
    (map-set contributor-stats
      { contributor: contributor }
      {
        total-contributed: (+ (get total-contributed existing-stats) amount),
        projects-supported: (+ (get projects-supported existing-stats) u1),
        rewards-earned: (get rewards-earned existing-stats)
      }
    )
  )
)

;; Update researcher profile
(define-private (update-researcher-profile (researcher principal) (amount-raised uint) (projects-created uint))
  (let
    (
      (existing-profile (default-to { name: "", institution: "", research-areas: "", total-raised: u0, projects-created: u0, success-rate: u0 }
                                   (map-get? researcher-profiles { researcher: researcher })))
    )
    (map-set researcher-profiles
      { researcher: researcher }
      {
        name: (get name existing-profile),
        institution: (get institution existing-profile),
        research-areas: (get research-areas existing-profile),
        total-raised: (+ (get total-raised existing-profile) amount-raised),
        projects-created: (+ (get projects-created existing-profile) projects-created),
        success-rate: (get success-rate existing-profile)
      }
    )
  )
)

;; Read-Only Functions

;; Get project details
(define-read-only (get-project-details (project-id uint))
  (map-get? projects { project-id: project-id })
)

;; Get milestone details
(define-read-only (get-milestone-details (project-id uint) (milestone-id uint))
  (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
)

;; Get contribution details
(define-read-only (get-contribution-details (project-id uint) (contributor principal))
  (map-get? contributions { project-id: project-id, contributor: contributor })
)

;; Get contributor statistics
(define-read-only (get-contributor-stats (contributor principal))
  (map-get? contributor-stats { contributor: contributor })
)

;; Get researcher profile
(define-read-only (get-researcher-profile (researcher principal))
  (map-get? researcher-profiles { researcher: researcher })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-projects: (var-get total-projects-created),
    total-funding: (var-get total-funding-raised),
    platform-fees: (var-get platform-fee-collected),
    next-project-id: (var-get next-project-id)
  }
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)


