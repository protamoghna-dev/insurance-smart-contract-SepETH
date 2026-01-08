// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract InsuranceSmartContract {
    address public insurer;
    uint256 public policyCounter;
    uint256 public claimCounter;
    
    struct Policy {
        uint256 policyId;
        address policyholder;
        uint256 premiumAmount;
        uint256 coverageAmount;
        uint256 duration; 
        uint256 startTime;
        bool isActive;
        bool premiumPaid;
    }
    
    struct Claim {
        uint256 claimId;
        uint256 policyId;
        address claimant;
        uint256 claimAmount;
        string reason;
        bool isApproved;
        bool isPaid;
        uint256 submissionTime;
    }
    
    mapping(uint256 => Policy) public policies;
    mapping(uint256 => Claim) public claims;
    mapping(address => uint256[]) public policyholderPolicies;
    mapping(uint256 => uint256[]) public policyClaims;
    
    event PolicyIssued(uint256 indexed policyId, address indexed policyholder, uint256 premiumAmount);
    event PremiumPaid(uint256 indexed policyId, address indexed policyholder, uint256 amount);
    event ClaimSubmitted(uint256 indexed claimId, uint256 indexed policyId, address indexed claimant);
    event ClaimApproved(uint256 indexed claimId, uint256 approvedAmount);
    event ClaimPaid(uint256 indexed claimId, address indexed claimant, uint256 paidAmount);
    
    modifier onlyInsurer() {
        require(msg.sender == insurer, "Only insurer can perform this action");
        _;
    }
    
    modifier policyExists(uint256 _policyId) {
        require(_policyId > 0 && _policyId <= policyCounter, "Policy does not exist");
        _;
    }
    
    modifier claimExists(uint256 _claimId) {
        require(_claimId > 0 && _claimId <= claimCounter, "Claim does not exist");
        _;
    }
    
    modifier onlyPolicyholder(uint256 _policyId) {
        require(policies[_policyId].policyholder == msg.sender, "Only policyholder can perform this action");
        _;
    }
    
    modifier validAddress(address _addr) {
        require(_addr != address(0), "Invalid address");
        _;
    }
    
    constructor() {
        insurer = msg.sender;
        policyCounter = 0;
        claimCounter = 0;
    }
    
    function issuePolicy(
        address _policyholder,
        uint256 _premiumAmount,
        uint256 _coverageAmount,
        uint256 _duration
    ) external onlyInsurer validAddress(_policyholder) returns (uint256) {
        require(_premiumAmount > 0, "Premium amount must be greater than 0");
        require(_coverageAmount > 0, "Coverage amount must be greater than 0");
        require(_duration > 0, "Duration must be greater than 0");
        
        policyCounter++;
        
        Policy memory newPolicy = Policy({
            policyId: policyCounter,
            policyholder: _policyholder,
            premiumAmount: _premiumAmount,
            coverageAmount: _coverageAmount,
            duration: _duration,
            startTime: 0,
            isActive: false,
            premiumPaid: false
        });
        
        policies[policyCounter] = newPolicy;
        policyholderPolicies[_policyholder].push(policyCounter);
        
        emit PolicyIssued(policyCounter, _policyholder, _premiumAmount);
        return policyCounter;
    }
    
    function payPremium(uint256 _policyId) external payable 
        policyExists(_policyId) 
        onlyPolicyholder(_policyId) 
    {
        Policy storage policy = policies[_policyId];
        require(!policy.premiumPaid, "Premium already paid");
        require(msg.value == policy.premiumAmount, "Incorrect premium amount");
        require(!policy.isActive, "Policy is already active");
        
        policy.premiumPaid = true;
        policy.isActive = true;
        policy.startTime = block.timestamp;
        
        emit PremiumPaid(_policyId, msg.sender, msg.value);
    }
    
    function submitClaim(
        uint256 _policyId,
        uint256 _claimAmount,
        string calldata _reason
    ) external policyExists(_policyId) onlyPolicyholder(_policyId) returns (uint256) {
        Policy storage policy = policies[_policyId];
        require(policy.isActive, "Policy is not active");
        require(policy.premiumPaid, "Premium not paid");
        require(block.timestamp <= policy.startTime + (policy.duration * 1 days), "Policy has expired");
        require(_claimAmount > 0, "Claim amount must be greater than 0");
        require(_claimAmount <= policy.coverageAmount, "Claim amount exceeds coverage");
        require(bytes(_reason).length > 0, "Reason is required");
        
        claimCounter++;
        
        Claim memory newClaim = Claim({
            claimId: claimCounter,
            policyId: _policyId,
            claimant: msg.sender,
            claimAmount: _claimAmount,
            reason: _reason,
            isApproved: false,
            isPaid: false,
            submissionTime: block.timestamp
        });
        
        claims[claimCounter] = newClaim;
        policyClaims[_policyId].push(claimCounter);
        
        emit ClaimSubmitted(claimCounter, _policyId, msg.sender);
        return claimCounter;
    }
    
    function approveClaim(uint256 _claimId) external onlyInsurer claimExists(_claimId) {
        Claim storage claim = claims[_claimId];
        Policy storage policy = policies[claim.policyId];
        
        require(!claim.isApproved, "Claim already approved");
        require(!claim.isPaid, "Claim already paid");
        require(policy.isActive, "Policy is not active");
        
        claim.isApproved = true;
        emit ClaimApproved(_claimId, claim.claimAmount);
    }
    
    function payClaim(uint256 _claimId) external onlyInsurer claimExists(_claimId) {
        Claim storage claim = claims[_claimId];
        require(claim.isApproved, "Claim not approved");
        require(!claim.isPaid, "Claim already paid");
        require(address(this).balance >= claim.claimAmount, "Insufficient contract balance");
        
        claim.isPaid = true;
        
        
        (bool success, ) = payable(claim.claimant).call{value: claim.claimAmount}("");
        require(success, "Claim payment failed");
        
        emit ClaimPaid(_claimId, claim.claimant, claim.claimAmount);
    }
    
    
    function getPolicy(uint256 _policyId) external view policyExists(_policyId) 
        returns (Policy memory) {
        return policies[_policyId];
    }
    
    function getClaim(uint256 _claimId) external view claimExists(_claimId) 
        returns (Claim memory) {
        return claims[_claimId];
    }
    
    function getPolicyholderPolicies(address _policyholder) external view 
        returns (uint256[] memory) {
        return policyholderPolicies[_policyholder];
    }
    
    function getPolicyClaims(uint256 _policyId) external view policyExists(_policyId)
        returns (uint256[] memory) {
        return policyClaims[_policyId];
    }
    
    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }
    
    function fundContract() external payable onlyInsurer {
        require(msg.value > 0, "Must send ETH to fund contract");
    }
    
    function withdrawFunds(uint256 _amount) external onlyInsurer {
        require(_amount <= address(this).balance, "Insufficient contract balance");
        (bool success, ) = payable(insurer).call{value: _amount}("");
        require(success, "Withdrawal failed");
    }
    
    function isPolicyValidForClaims(uint256 _policyId) external view 
        policyExists(_policyId) returns (bool) {
        Policy storage policy = policies[_policyId];
        return policy.isActive && 
               policy.premiumPaid && 
               block.timestamp <= policy.startTime + (policy.duration * 1 days);
    }
    
    
    function isPolicyActive(uint256 _policyId) external view policyExists(_policyId) returns (bool) {
        return policies[_policyId].isActive;
    }
}
