# Script to create a branch, commit, push, and create a pull request
# Usage: .\create-pr.ps1 -BranchName "feature/update-submodule" -PRTitle "Update React Submodule" -PRBody "Updated react submodule to latest commit"

param(
    [string]$BranchName = "feature/update-react-submodule",
    [string]$PRTitle = "Update React Submodule",
    [string]$PRBody = "Updated react submodule to latest commit",
    [string]$BaseBranch = "main"
)

# Get repository info
$remoteUrl = git remote get-url origin
if ($remoteUrl -match "github\.com[:/]([^/]+)/([^/]+)\.git") {
    $owner = $matches[1]
    $repo = $matches[2] -replace '\.git$', ''
} else {
    Write-Host "Error: Could not parse GitHub repository URL" -ForegroundColor Red
    exit 1
}

Write-Host "Repository: $owner/$repo" -ForegroundColor Green
Write-Host "Creating branch: $BranchName" -ForegroundColor Yellow

# Check if branch already exists locally
$existingBranch = git branch --list $BranchName
if ($existingBranch) {
    Write-Host "Branch $BranchName already exists locally. Switching to it..." -ForegroundColor Yellow
    git checkout $BranchName
} else {
    # Create and checkout new branch
    git checkout -b $BranchName
}

# Stage all changes
Write-Host "Staging changes..." -ForegroundColor Yellow
git add -A

# Check if there are changes to commit
$status = git status --porcelain
if (-not $status) {
    Write-Host "No changes to commit. Exiting." -ForegroundColor Yellow
    exit 0
}

# Commit changes
Write-Host "Committing changes..." -ForegroundColor Yellow
$commitMessage = if ($PRTitle) { $PRTitle } else { "Update: $BranchName" }
git commit -m $commitMessage

# Push branch to GitHub
Write-Host "Pushing branch to GitHub..." -ForegroundColor Yellow
git push -u origin $BranchName

if ($LASTEXITCODE -ne 0) {
    Write-Host "Error: Failed to push branch. Make sure you have push access." -ForegroundColor Red
    exit 1
}

Write-Host "Branch pushed successfully!" -ForegroundColor Green

# Check if GitHub CLI is available
$ghAvailable = Get-Command gh -ErrorAction SilentlyContinue
if ($ghAvailable) {
    Write-Host "Creating pull request using GitHub CLI..." -ForegroundColor Yellow
    gh pr create --title $PRTitle --body $PRBody --base $BaseBranch --head $BranchName
    if ($LASTEXITCODE -eq 0) {
        Write-Host "Pull request created successfully!" -ForegroundColor Green
        exit 0
    }
}

# Fallback: Use GitHub API
Write-Host "GitHub CLI not available. Using GitHub API..." -ForegroundColor Yellow

# Check for GitHub token
$token = $env:GITHUB_TOKEN
if (-not $token) {
    Write-Host "Warning: GITHUB_TOKEN environment variable not set." -ForegroundColor Yellow
    Write-Host "To create a PR automatically, set GITHUB_TOKEN environment variable." -ForegroundColor Yellow
    Write-Host "You can create a PR manually at: https://github.com/$owner/$repo/compare/$BaseBranch...$BranchName" -ForegroundColor Cyan
    exit 0
}

# Create PR using GitHub API
$headers = @{
    "Authorization" = "token $token"
    "Accept" = "application/vnd.github.v3+json"
}

$body = @{
    title = $PRTitle
    body = $PRBody
    head = $BranchName
    base = $BaseBranch
} | ConvertTo-Json

try {
    $response = Invoke-RestMethod -Uri "https://api.github.com/repos/$owner/$repo/pulls" -Method Post -Headers $headers -Body $body -ContentType "application/json"
    Write-Host "Pull request created successfully!" -ForegroundColor Green
    Write-Host "PR URL: $($response.html_url)" -ForegroundColor Cyan
} catch {
    Write-Host "Error creating pull request: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "You can create a PR manually at: https://github.com/$owner/$repo/compare/$BaseBranch...$BranchName" -ForegroundColor Cyan
    exit 1
}
