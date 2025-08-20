import { auth, db } from './supabase.js';
import { razorpay } from './razorpay.js';

// --- GLOBAL STATE ---
let currentUser = null;
let currentUserProfile = null;
let courses = [];
let challenges = [];
let appStats = { students: 0, courses: 0, successRate: 95 };

// --- INITIALIZATION ---
document.addEventListener('DOMContentLoaded', () => {
    initTheme();
    initMobileNav();
    initSmoothScroll();
    initEventListeners();
    handleAuth();
});

function initTheme() {
    const themeToggle = document.getElementById('theme-toggle');
    if (!themeToggle) return;
    const html = document.documentElement;
    const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
    const savedTheme = localStorage.getItem('theme');

    if (savedTheme === 'dark' || (!savedTheme && prefersDark)) {
        html.classList.add('dark');
    }

    themeToggle.addEventListener('click', () => {
        html.classList.toggle('dark');
        localStorage.setItem('theme', html.classList.contains('dark') ? 'dark' : 'light');
    });
}

function initMobileNav() {
    const navToggle = document.getElementById('navToggle');
    const navMenu = document.getElementById('navMenu');
    if (!navToggle || !navMenu) return;

    navToggle.addEventListener('click', () => {
        navMenu.classList.toggle('nav-menu-active');
        navToggle.classList.toggle('nav-toggle-active');
    });

    navMenu.querySelectorAll('.nav-link').forEach(link => {
        link.addEventListener('click', () => {
            if (link.getAttribute('href').startsWith('#')) {
                navMenu.classList.remove('nav-menu-active');
                navToggle.classList.remove('nav-toggle-active');
            }
        });
    });
}

function initSmoothScroll() {
    document.querySelectorAll('a[href^="#"]').forEach(anchor => {
        anchor.addEventListener('click', function (e) {
            e.preventDefault();
            const targetId = this.getAttribute('href');
            if (targetId && targetId.length > 1 && targetId !== '#') { 
                const targetElement = document.querySelector(targetId);
                if (targetElement) {
                    const offsetTop = targetElement.getBoundingClientRect().top + window.pageYOffset - 80;
                    window.scrollTo({ top: offsetTop, behavior: 'smooth' });
                }
            }
        });
    });
}

function initEventListeners() {
    // Auth form toggling
    document.getElementById('show-signup')?.addEventListener('click', (e) => {
        e.preventDefault();
        document.getElementById('signin-page').classList.remove('active');
        document.getElementById('signup-page').classList.add('active');
    });
    document.getElementById('show-signin')?.addEventListener('click', (e) => {
        e.preventDefault();
        document.getElementById('signup-page').classList.remove('active');
        document.getElementById('signin-page').classList.add('active');
    });

    // Auth form submissions
    document.getElementById('signin-form')?.addEventListener('submit', handleSignIn);
    document.getElementById('signup-form')?.addEventListener('submit', handleSignUp);
    document.getElementById('logout-btn')?.addEventListener('click', handleSignOut);

    // General page actions
    document.body.addEventListener('click', (e) => {
        const target = e.target.closest('[data-action]');
        if (!target) return;

        const action = target.dataset.action;
        const id = target.dataset.id;

        switch (action) {
            case 'view-course':
                viewCourse(id);
                break;
            case 'start-challenge':
                startChallenge(id);
                break;
            case 'upgrade-to-pro':
                handleUpgradeToPro();
                break;
            case 'close-modal':
                closeAllModals();
                break;
            case 'play-video':
                playVideo(target.dataset.courseId, target.dataset.videoId);
                break;
            case 'back-to-home':
                backToHome();
                break;
        }
    });
}

// --- AUTHENTICATION ---
async function handleAuth() {
    const { data: { session } } = await auth.getSession();
    if (session) {
        currentUser = session.user;
        await loadUserProfile();
        showApp();
    } else {
        showAuth();
    }

    auth.onAuthStateChange(async (_event, session) => {
        currentUser = session?.user || null;
        if (currentUser) {
            await loadUserProfile();
            showApp();
        } else {
            currentUserProfile = null;
            showAuth();
        }
    });
}

async function loadUserProfile() {
    if (!currentUser) return;
    try {
        let { data: profile, error } = await db.getUserProfile(currentUser.id);

        // PostgREST error code for "Not Found"
        if (error && error.code === 'PGRST116') {
            // Profile doesn't exist, so create it
            const { data: newProfileData } = await db.createUserProfile(currentUser.id, {
                full_name: currentUser.user_metadata?.full_name || 'New User',
                email: currentUser.email,
            });
            profile = newProfileData?.[0];
        } else if (profile && !profile.full_name && currentUser.user_metadata?.full_name) {
            // Profile exists but name is missing, update it from auth metadata
            const { data: updatedProfileData } = await db.updateUserProfile(currentUser.id, {
                full_name: currentUser.user_metadata.full_name
            });
            profile = { ...profile, ...updatedProfileData?.[0] };
        } else if (error) {
            // For other errors, throw them to be caught by the catch block
            throw error;
        }

        currentUserProfile = profile;
        updateUIForUser();
    } catch (err) {
        console.error('Profile loading/creation error:', err);
        // Create a fallback profile object to prevent the UI from breaking
        currentUserProfile = {
            full_name: currentUser.user_metadata?.full_name || 'User',
            email: currentUser.email,
            plan_type: 'free',
            points: 0
        };
        updateUIForUser();
    }
}

async function handleSignIn(e) {
    e.preventDefault();
    const email = document.getElementById('signin-email').value;
    const password = document.getElementById('signin-password').value;
    const { error } = await auth.signIn(email, password);
    if (error) alert(`Sign in failed: ${error.message}`);
}

async function handleSignUp(e) {
    e.preventDefault();
    const name = document.getElementById('signup-name').value;
    const email = document.getElementById('signup-email').value;
    const password = document.getElementById('signup-password').value;
    
    if (!name.trim()) {
        alert('Please enter your full name.');
        return;
    }

    const { error } = await auth.signUp(email, password, { full_name: name });
    if (error) {
        alert(`Sign up failed: ${error.message}`);
    } else {
        alert('Sign up successful! Please check your email to verify your account.');
    }
}

async function handleSignOut() {
    await auth.signOut();
}

function showApp() {
    document.getElementById('auth-container').style.display = 'none';
    document.getElementById('app').style.display = 'block';
    loadAppData();
}

function showAuth() {
    document.getElementById('auth-container').style.display = 'flex';
    document.getElementById('app').style.display = 'none';
}

function updateUIForUser() {
    if (!currentUserProfile) return;
    document.getElementById('user-name').textContent = currentUserProfile.full_name || 'Profile';
    document.getElementById('user-points').textContent = `${currentUserProfile.points || 0} pts`;
    
    // Update pricing buttons based on plan
    const upgradeBtn = document.querySelector('[data-action="upgrade-to-pro"]');
    const freePlanBtn = document.querySelector('.pricing-card:first-child button');
    if (currentUserProfile.plan_type === 'pro') {
        if (upgradeBtn) {
            upgradeBtn.textContent = 'You are a Pro!';
            upgradeBtn.disabled = true;
        }
        if (freePlanBtn) {
            freePlanBtn.textContent = 'Downgrade';
            freePlanBtn.disabled = true;
        }
    } else {
        if (upgradeBtn) {
            upgradeBtn.textContent = 'Upgrade to Pro';
            upgradeBtn.disabled = false;
        }
        if (freePlanBtn) {
            freePlanBtn.textContent = 'Current Plan';
            freePlanBtn.disabled = true;
        }
    }
}

// --- DATA LOADING & RENDERING ---
async function loadAppData() {
    await Promise.all([
        loadCourses(),
        loadChallenges(),
        loadLeaderboard(),
        loadAppStats()
    ]);
}

async function loadAppStats() {
    try {
        const [studentsResult, coursesResult] = await Promise.all([
            db.getTotalStudents(),
            db.getTotalCourses()
        ]);
        
        appStats.students = studentsResult.data || 0;
        appStats.courses = coursesResult.data || 0;
        appStats.successRate = 95; // Fixed as requested
        
        updateHeroStats();
    } catch (error) {
        console.error('Error loading app stats:', error);
        // Use fallback values
        appStats = { students: 85000, courses: 150, successRate: 95 };
        updateHeroStats();
    }
}

function updateHeroStats() {
    const statNumbers = document.querySelectorAll('.stat-number');
    if (statNumbers.length >= 3) {
        statNumbers[0].textContent = `${appStats.students.toLocaleString()}+`;
        statNumbers[1].textContent = `${appStats.courses}+`;
        statNumbers[2].textContent = `${appStats.successRate}%`;
    }
}

async function loadCourses() {
    try {
        const { data, error } = await db.getCourses();
        if (error) {
            console.error('Error fetching courses:', error);
            return;
        }
        courses = data || [];
        renderCourses(courses.filter(c => !c.is_coming_soon), 'courses-grid');
        renderCourses(courses.filter(c => c.is_coming_soon), 'coming-soon-grid');
    } catch (err) {
        console.error('Courses loading error:', err);
        courses = [];
    }
}

function renderCourses(courseData, gridId) {
    const grid = document.getElementById(gridId);
    if (!grid) return;
    if (courseData.length === 0) {
        grid.innerHTML = `<p>No courses here yet. Stay tuned!</p>`;
        return;
    }
    grid.innerHTML = courseData.map(course => `
        <div class="course-card">
            <div class="course-image">
                <img src="${course.thumbnail_url || 'https://img-wrapper.vercel.app/image?url=https://img-wrapper.vercel.app/image?url=https://img-wrapper.vercel.app/image?url=https://placehold.co/400x200/6366f1/ffffff?text=Course'}" alt="${course.title}">
                ${course.is_coming_soon ? `<div class="course-badge coming-soon-badge">Coming Soon</div>` : `<div class="course-badge">${course.difficulty_level}</div>`}
            </div>
            <div class="course-content">
                <h3 class="course-title">${course.title}</h3>
                <p class="course-description">${course.description}</p>
                ${!course.is_coming_soon ? `
                <div class="course-meta">
                    <span>📚 45 Videos</span>
                    <span>🏆 Mock Tests</span>
                </div>
                <div class="course-price">
                    <span class="price-current">₹${course.price_monthly}/month</span>
                    <span class="price-original">₹${course.original_price}</span>
                </div>
                <button class="btn btn-primary btn-full" data-action="view-course" data-id="${course.id}">Enroll Now</button>
                ` : `<button class="btn btn-outline btn-full" disabled>Notify Me (Soon)</button>`}
            </div>
        </div>
    `).join('');
}

async function loadChallenges() {
    try {
        const { data, error } = await db.getChallenges();
        if (error) {
            console.error('Error fetching challenges:', error);
            return;
        }
        challenges = data || [];
        const container = document.getElementById('challenge-cards');
        if (!container) return;
        if (challenges.length === 0) {
            container.innerHTML = `<p>No challenges available right now.</p>`;
            return;
        }
        container.innerHTML = challenges.map(challenge => `
            <div class="challenge-card">
                <div class="challenge-icon">${challenge.icon_emoji || '💻'}</div>
                <h4 class="challenge-title">${challenge.title}</h4>
                <p class="challenge-description">${challenge.description}</p>
                <div class="challenge-meta">
                    <span class="difficulty ${challenge.difficulty_level.toLowerCase()}">${challenge.difficulty_level}</span>
                    <span class="points">+${challenge.points_reward} pts</span>
                </div>
                <button class="btn btn-secondary btn-full" data-action="start-challenge" data-id="${challenge.id}">Start Challenge</button>
            </div>
        `).join('');
    } catch (err) {
        console.error('Challenges loading error:', err);
        challenges = [];
    }
}

async function loadLeaderboard() {
    try {
        const { data, error } = await db.getLeaderboard(5);
        if (error) {
            console.error('Error fetching leaderboard:', error);
            return;
        }
        const list = document.getElementById('leaderboard-list');
        if (!list) return;
        if (!data || data.length === 0) {
            list.innerHTML = `<p>Leaderboard is empty. Be the first!</p>`;
            return;
        }
        list.innerHTML = data.map((user, index) => `
            <div class="leaderboard-item">
                <span class="rank rank-${index + 1}">${index + 1}</span>
                <span class="name">${user.full_name || 'Anonymous'}</span>
                <span class="points">${user.points || 0} pts</span>
            </div>
        `).join('');
    } catch (err) {
        console.error('Leaderboard loading error:', err);
        const list = document.getElementById('leaderboard-list');
        if (list) {
            list.innerHTML = `<p>Unable to load leaderboard.</p>`;
        }
    }
}

// --- MODALS & ACTIONS ---
function closeAllModals() {
    document.querySelectorAll('.modal-overlay').forEach(modal => modal.style.display = 'none');
}

function backToHome() {
    closeAllModals();
    document.querySelector('#home').scrollIntoView({ behavior: 'smooth' });
}

async function viewCourse(courseId) {
    const course = courses.find(c => c.id === courseId);
    if (!course) return;

    const modal = document.getElementById('course-modal');
    const modalBody = document.getElementById('course-modal-body');
    document.getElementById('course-modal-title').textContent = course.title;
    
    modalBody.innerHTML = `<div class="loader"></div>`;
    modal.style.display = 'flex';

    try {
        const [videosResult, progressResult] = await Promise.all([
            db.getCourseVideos(courseId),
            db.getUserVideoProgress(currentUser.id, courseId)
        ]);

        if (videosResult.error) throw videosResult.error;
        if (progressResult.error) throw progressResult.error;

        const videos = videosResult.data || [];
        const progress = progressResult.data || [];

        if (videos.length === 0) {
            modalBody.innerHTML = `<div class="course-layout"><div class="video-player-area"><p>No videos found for this course yet. Please check back later.</p><button class="btn btn-outline btn-small" data-action="back-to-home">🏠 Back to Home</button></div></div>`;
            return;
        }

        const completedVideoIds = new Set(progress.filter(p => p.completed_at).map(p => p.video_id));

        videos.forEach(video => {
            video.is_completed = completedVideoIds.has(video.id);
            video.is_unlocked = false;

            if (video.order_index === 1) {
                video.is_unlocked = true;
            } else {
                const prevVideo = videos.find(v => v.order_index === video.order_index - 1);
                if (prevVideo && completedVideoIds.has(prevVideo.id)) {
                    const prevVideoProgress = progress.find(p => p.video_id === prevVideo.id);
                    const unlockTime = new Date(new Date(prevVideoProgress.completed_at).getTime() + 12 * 60 * 60 * 1000);
                    if (new Date() >= unlockTime) {
                        video.is_unlocked = true;
                    }
                }
            }
            
            if (currentUserProfile.plan_type !== 'pro' && video.order_index > 2) {
                video.is_unlocked = false;
            }
        });

        modalBody.innerHTML = `
            <div class="course-layout">
                <div class="video-player-area">
                    <div class="video-controls">
                        <button class="btn btn-outline btn-small" data-action="back-to-home">🏠 Back to Home</button>
                    </div>
                    <div class="video-container">
                        <video id="main-video-player" controls style="background:#000; width:100%; border-radius: 0.5rem;"></video>
                    </div>
                    <div id="video-player-message" class="player-message">Select a video from the playlist to begin.</div>
                </div>
                <div class="video-playlist-area">
                    <h4>Course Content</h4>
                    <ul class="video-playlist">
                        ${videos.map(video => `
                            <li class="playlist-item ${video.is_unlocked ? '' : 'locked'} ${video.is_completed ? 'completed' : ''}" 
                                ${video.is_unlocked ? `data-action="play-video" data-video-id="${video.id}" data-course-id="${course.id}"` : ''}>
                                <span class="playlist-icon">${video.is_completed ? '✅' : (video.is_unlocked ? '▶️' : '🔒')}</span>
                                <span class="playlist-title">${video.order_index}. ${video.title}</span>
                                ${!video.is_unlocked && currentUserProfile.plan_type === 'free' && video.order_index > 2 ? '<span class="upgrade-hint">Upgrade to Pro</span>' : ''}
                            </li>
                        `).join('')}
                        ${currentUserProfile.plan_type === 'free' ? `
                            <li class="playlist-item upgrade-prompt">
                                <span class="playlist-icon">⚡</span>
                                <span class="playlist-title">Upgrade to Pro to unlock all videos!</span>
                                <button class="btn btn-primary btn-small" data-action="upgrade-to-pro">Upgrade</button>
                            </li>
                        ` : ''}
                    </ul>
                </div>
            </div>
        `;
        
        const videoPlayer = document.getElementById('main-video-player');
        videoPlayer.addEventListener('timeupdate', () => handleVideoProgress(videoPlayer, courseId));
    } catch (err) {
        console.error('Error loading course:', err);
        modalBody.innerHTML = `<div class="course-layout"><div class="video-player-area"><p>Error loading course content. Please try again later.</p><button class="btn btn-outline btn-small" data-action="back-to-home">🏠 Back to Home</button></div></div>`;
    }
}

async function playVideo(courseId, videoId) {
    try {
        const { data: videos } = await db.getCourseVideos(courseId);
        const video = videos.find(v => v.id === videoId);
        if (!video) return;

        // Security check: Verify video is actually unlocked
        const { data: progress } = await db.getUserVideoProgress(currentUser.id, courseId);
        let isUnlocked = false;
        
        if (video.order_index === 1) {
            isUnlocked = true;
        } else if (currentUserProfile.plan_type === 'pro') {
            const prevVideo = videos.find(v => v.order_index === video.order_index - 1);
            const prevVideoProgress = progress?.find(p => p.video_id === prevVideo?.id);
            if(prevVideoProgress?.completed_at) {
                const unlockTime = new Date(new Date(prevVideoProgress.completed_at).getTime() + 12 * 60 * 60 * 1000);
                if (new Date() > unlockTime) {
                    isUnlocked = true;
                }
            }
        } else if (currentUserProfile.plan_type === 'free' && video.order_index <= 2) {
            isUnlocked = true;
        }

        if (!isUnlocked) {
            alert('This video is locked. Complete previous videos or upgrade to Pro to access.');
            return;
        }

        const videoPlayer = document.getElementById('main-video-player');
        const playerMessage = document.getElementById('video-player-message');
        
        videoPlayer.pause();
        videoPlayer.removeAttribute('src');
        videoPlayer.load();
        
        videoPlayer.dataset.videoId = videoId;
        
        playerMessage.textContent = 'Loading video...';
        playerMessage.style.display = 'block';
        
        const handleCanPlay = async () => {
            try {
                await videoPlayer.play();
                playerMessage.style.display = 'none';
                
                document.querySelectorAll('.playlist-item').forEach(item => item.classList.remove('active'));
                document.querySelector(`[data-video-id="${videoId}"]`)?.classList.add('active');
            } catch (error) {
                console.error('Error playing video:', error);
                playerMessage.textContent = 'Error loading video. Please try again.';
            }
            videoPlayer.removeEventListener('canplay', handleCanPlay);
        };
        
        const handleLoadError = () => {
            playerMessage.textContent = 'Failed to load video. Please check your connection.';
            playerMessage.style.display = 'block';
            videoPlayer.removeEventListener('error', handleLoadError);
        };
        
        videoPlayer.addEventListener('canplay', handleCanPlay);
        videoPlayer.addEventListener('error', handleLoadError);
        
        videoPlayer.src = video.video_url;
    } catch (err) {
        console.error('Error playing video:', err);
        alert('Error loading video. Please try again.');
    }
}

async function handleVideoProgress(player, courseId) {
    const videoId = player.dataset.videoId;
    if (!videoId) return;

    const progress = (player.currentTime / player.duration) * 100;
    
    if (progress >= 90) {
        try {
            const { data: existingProgress } = await db.getVideoProgress(currentUser.id, videoId);
            if (!existingProgress || !existingProgress.completed_at) {
                await db.updateVideoProgress(currentUser.id, videoId, courseId, { 
                    progress_percentage: 100, 
                    completed_at: new Date().toISOString() 
                });
                
                const {data: videos} = await db.getCourseVideos(courseId);
                const video = videos.find(v => v.id === videoId);
                if (video) {
                    await db.addUserPoints(currentUser.id, video.points_reward, 'video', videoId, `Completed video: ${video.title}`);
                }
                
                viewCourse(courseId);
                loadUserProfile();
            }
        } catch (err) {
            console.error('Error updating progress:', err);
        }
    }
}

function startChallenge(challengeId) {
    alert(`Starting challenge ${challengeId}. Challenge system coming soon!`);
}

async function handleUpgradeToPro() {
    try {
        const { data: order, error: orderError } = await razorpay.createOrder(210);
        if (orderError) {
            alert('Could not create payment order. Please try again.');
            return;
        }

        const { data: paymentRecord, error: dbError } = await db.createPayment(currentUser.id, {
            amount: 210,
            status: 'initiated',
            razorpay_order_id: order.id
        });
        if (dbError) {
            alert('Could not save payment record. Please try again.');
            return;
        }

        razorpay.initiatePayment(
            order,
            currentUser.email,
            async (response) => {
                await db.updatePayment(paymentRecord[0].id, {
                    status: 'successful',
                    razorpay_payment_id: response.razorpay_payment_id
                });
                await db.updateUserProfile(currentUser.id, { plan_type: 'pro' });
                alert('🎉 Payment Successful! You are now a Pro Learner.');
                await loadUserProfile();
            },
            async (failureReason) => {
                await db.updatePayment(paymentRecord[0].id, { status: 'failed' });
                alert(`Payment failed: ${failureReason}`);
            }
        );
    } catch (err) {
        console.error('Payment error:', err);
        alert('Payment processing error. Please try again.');
    }
}
