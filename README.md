# SciFund 🗂️ - Open Research Funding Platform

SciFund is a decentralized crowdfunding platform built on the Stacks blockchain that enables transparent funding of academic research projects. Researchers can create funding campaigns, and supporters can contribute STX tokens to advance scientific knowledge.

## 🎯 Purpose

SciFund bridges the gap between researchers seeking funding and the global community interested in supporting scientific advancement. By leveraging blockchain technology, we ensure transparency, immutability, and global accessibility for research funding.

## ✨ Key Features

### For Researchers
- **Create Research Proposals**: Submit detailed research projects with funding goals
- **Transparent Funding**: All contributions and fund usage are recorded on-chain
- **Milestone-based Releases**: Receive funds as research milestones are achieved
- **Global Reach**: Access funding from supporters worldwide

### For Supporters
- **Discover Research**: Browse and evaluate research proposals
- **Transparent Contributions**: See exactly how funds are used
- **Impact Tracking**: Follow research progress and outcomes
- **Community Engagement**: Participate in the scientific funding ecosystem

## 🏗️ System Architecture

SciFund consists of two main smart contracts:

### 1. Research Funding Contract (`research-funding.clar`)
- Manages research project creation and funding campaigns
- Handles contribution collection and goal tracking
- Implements milestone-based fund distribution
- Provides project status management and updates

### 2. Funding Pool Contract (`funding-pool.clar`)
- Manages the overall funding pool and treasury
- Handles fee collection and platform sustainability
- Implements contributor rewards and incentives
- Provides analytics and reporting functionality

## 🔧 Technology Stack

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contracts**: Clarity Language
- **Development**: Clarinet Framework
- **Testing**: Vitest & TypeScript
- **CI/CD**: GitHub Actions

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/timotalatu-netizen/scifund.git
cd scifund

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Contract Deployment

```bash
# Deploy to devnet
clarinet deploy --devnet

# Deploy to testnet  
clarinet deploy --testnet
```

## 📋 Smart Contract Functions

### Research Funding Contract

#### Public Functions
- `create-research-project`: Create a new research funding campaign
- `contribute-to-project`: Contribute STX to a research project
- `complete-milestone`: Mark a research milestone as completed
- `withdraw-funds`: Withdraw funds after milestone completion
- `update-project-status`: Update project status and progress

#### Read-Only Functions
- `get-project-details`: Retrieve detailed project information
- `get-project-contributions`: Get contribution history
- `get-contributor-info`: Get contributor participation details
- `get-platform-stats`: View platform statistics

### Funding Pool Contract

#### Public Functions
- `initialize-pool`: Initialize the funding pool
- `deposit-to-pool`: Add funds to the global pool
- `allocate-pool-funds`: Distribute pool funds to projects
- `claim-rewards`: Claim contributor rewards
- `update-pool-settings`: Modify pool parameters

#### Read-Only Functions
- `get-pool-balance`: Check total pool balance
- `get-allocation-history`: View fund allocation history
- `get-reward-info`: Get reward calculation details
- `get-pool-statistics`: Comprehensive pool analytics

## 🧪 Testing

Run the comprehensive test suite:

```bash
# Run all tests
npm test

# Run specific test files
npm test research-funding
npm test funding-pool

# Generate coverage report
npm run test:coverage
```

## 🔄 Continuous Integration

The project includes automated CI/CD pipeline that:
- Validates contract syntax with `clarinet check`
- Runs comprehensive test suites
- Performs security analysis
- Generates deployment artifacts

## 🤝 Contributing

We welcome contributions to SciFund! Please see our contributing guidelines and code of conduct.

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run the test suite
6. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🌟 Vision

SciFund aims to democratize research funding by creating a transparent, efficient, and accessible platform that connects researchers with global supporters. Together, we can accelerate scientific discovery and innovation.

---

**Built with ❤️ for the scientific community on Stacks blockchain**
