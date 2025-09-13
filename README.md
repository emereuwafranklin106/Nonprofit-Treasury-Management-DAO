# 🏛️ Nonprofit Treasury Management DAO

A decentralized autonomous organization (DAO) smart contract built on Stacks blockchain that enables NGOs to manage donations with complete transparency and milestone-based fund disbursement.

## 🌟 Features

- 💰 **Transparent Donations**: Public donation tracking with full transparency
- 🗳️ **Democratic Governance**: Voting-based proposal system for fund allocation
- 🎯 **Milestone Tracking**: Progress-based fund release mechanism
- 👥 **DAO Membership**: Community-driven decision making
- 📊 **Public Accountability**: All transactions and votes are publicly visible
- 🔒 **Secure Treasury**: Smart contract-managed fund security

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
clarinet new nonprofit-treasury-dao
cd nonprofit-treasury-dao
```

Copy the contract code into `contracts/Nonprofit-Treasury-Management.clar`

## 📖 Usage

### 💸 Making Donations

```clarity
(contract-call? .Nonprofit-Treasury-Management donate u1000000)
```

### 🤝 Joining the DAO

```clarity
(contract-call? .Nonprofit-Treasury-Management join-dao)
```

### 📝 Creating Proposals

```clarity
(contract-call? .Nonprofit-Treasury-Management create-proposal 
  "School Supplies" 
  "Purchase educational materials for rural schools" 
  u500000 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### 🗳️ Voting on Proposals

```clarity
(contract-call? .Nonprofit-Treasury-Management vote-on-proposal u1 true)
```

### ✅ Creating Milestones

```clarity
(contract-call? .Nonprofit-Treasury-Management create-milestone 
  u1 
  "Phase 1 Complete" 
  "Purchased and distributed 100 textbooks" 
  u250000)
```

### 📊 Voting on Milestone Completion

```clarity
(contract-call? .Nonprofit-Treasury-Management vote-milestone-completion u1)
```

## 🔍 Read-Only Functions

- `get-proposal` - View proposal details
- `get-milestone` - View milestone information  
- `get-donor-info` - Check donor statistics
- `get-treasury-balance` - View total funds
- `is-dao-member` - Check membership status

## 🏗️ Contract Architecture

### Core Components

1. **Treasury Management** 💰
   - Secure fund storage
   - Transparent balance tracking
   - Automated disbursements

2. **Proposal System** 📋
   - Democratic proposal creation
   - Time-limited voting periods
   - Execution based on majority vote

3. **Milestone Tracking** 🎯
   - Progress-based fund release
   - Community verification
   - Accountability measures

4. **Governance** 🏛️
   - Voting power based on donations
   - DAO membership system
   - Democratic decision making

## 🧪 Testing

```bash
clarinet test
```

## 🔐 Security Features

- ✅ Authorization checks for all critical functions
- ✅ Input validation and error handling
- ✅ Reentrancy protection
- ✅ Emergency pause functionality
- ✅ Transparent fund tracking

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🆘 Support

For support and questions, please open an issue in the GitHub repository.

---

Built with ❤️ for transparent nonprofit management on Stacks blockchain
```

**Git Commit Message:**
```
feat: implement nonprofit treasury management DAO with milestone-based disbursement
```

**GitHub Pull Request Title:**
```
🏛️ Add Nonprofit Treasury Management DAO Smart Contract
```

**GitHub Pull Request Description:**
```
## 🎯 Summary
This PR introduces a comprehensive Nonprofit Treasury Management DAO smart contract that enables transparent donation management and milestone-based fund disbursement for NGOs.

## ✨ Features Added
- 💰 Transparent donation system with public tracking
- 🗳️ Democratic proposal and voting mechanism
- 🎯 Milestone-based fund release system
- 👥 DAO membership and governance structure
- 📊 Complete transparency and accountability features
- 🔒 Secure treasury management with emergency controls

## 🔧 Technical Implementation
- Built with Clarity smart contract language for Stacks blockchain
- 150+ lines of production-ready code
- Comprehensive error handling and input validation
- Gas-optimized functions for cost-effective operations
